function runSimulinkComparison()
%RUNSIMULINKCOMPARISON Does the Simulink model behave like the MATLAB code?
%   Simulates every wind scenario in both, prints the largest differences and
%   saves a picture of the model. Simulink is required.

% Make the project functions available when the session is not initialised.
projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
if isempty(which("getTurbineParameters"))
    run(fullfile(projectRoot, "startup.m"));
end

controller = createFuzzyController();
fprintf("\nLargest difference between Simulink and MATLAB\n");
fprintf("  %-22s %8s %14s %14s %16s\n", "Scenario", "Samples", "Rotor speed", "Pitch angle", "Command");
for scenario = simulationConfig().scenarios
    results = simulateScenario(scenario, controller);
    modelName = buildClosedLoopModel(scenario);
    closeModel = onCleanup(@() close_system(modelName, 0));
    output = sim(modelName);
    fprintf("  %-22s %8d %10.1e rpm %10.1e deg %10.1e deg/s\n", scenario.name, numel(output.tout), ...
        max(abs(output.yout(:, 1) - results.rotorSpeed)) * 60 / (2 * pi), ...
        max(abs(rad2deg(output.yout(:, 3)) - results.pitchAngleDeg)), ...
        max(abs(output.yout(:, 2) - results.pitchRateCommandDeg)));

    if scenario.name == "wind_step"
        figurePath = fullfile(projectRoot, "results", "figures", "closed_loop_simulink_model.png");
        print("-s" + modelName, figurePath, "-dpng", "-r130");
    end
    clear closeModel
end
fprintf("  Figure: %s\n", figurePath);
end
