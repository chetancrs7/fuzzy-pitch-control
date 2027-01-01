function results = runScenarios(names, controllerTypes)
%RUNSCENARIOS Every wind scenario with both controllers.
%   RESULTS = RUNSCENARIOS() simulates all scenarios of simulationConfig with
%   the fuzzy and the PID controller, prints what happened after each change of
%   the wind, and stores for each run
%     - the complete experiment in results/simulations/SCENARIO
%     - a figure in results/figures
%   RESULTS = RUNSCENARIOS(NAMES, CONTROLLERTYPES) runs a selection, for example
%   runScenarios("wind_step", "pid").
%
%   Both controllers get the same turbine, actuator, wind, start values and time
%   step. The output describes each run and does not rate the controllers.

arguments
    names (1,:) string = string.empty
    controllerTypes (1,:) string = ["fuzzy", "pid"]
end

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end
if isempty(names)
    names = [simulationConfig().scenarios.name];
end

results = struct();
for name = names
    for type = lower(controllerTypes)
        experiment = createExperiment(name, type);
        simulation = simulateExperiment(experiment);
        results.(name).(type) = simulation;
        runTitle = experiment.title + ", " + replace(type, "pid", "PID") + " controller";

        dataPath = saveSimulationResult(experiment, simulation);
        figureHandle = plotClosedLoopResults(simulation, runTitle);
        figurePath = saveProjectFigure(name + "_" + type + "_overview", figureHandle);
        close(figureHandle);

        printRun(experiment, simulation, runTitle);
        fprintf("  Data:   %s\n  Figure: %s\n", dataPath, figurePath);
    end
end
end

function printRun(experiment, simulation, runTitle)
%PRINTRUN Show the behaviour of one simulation in numbers.
printClosedLoopResults(simulation, runTitle);
if ~simulation.isComplete
    fprintf("  STOPPED at %.1f of %.1f s: %s\n", ...
        simulation.time(end), experiment.duration, simulation.stopReason);
end

changeTimes = experiment.wind.startTime;
if experiment.wind.type == "constant"
    changeTimes = 0; % the reaction to the start values
end
fprintf("  %-20s %17s %10s %10s %17s %9s %9s\n", "Wind change", "Rotor speed", ...
    "Peak", "Recovery", "Pitch angle", "Command", "Movement");
responses = measureWindResponses(simulation, changeTimes);
for row = 1:height(responses)
    response = responses(row, :);
    fprintf("  %5.1f s: %4.1f->%4.1f  %6.3f-%6.3f rpm %8.2f s %8.2f s " + ...
        "%6.2f->%5.2f deg %5.2f deg/s %5.2f deg/s\n", response.StartTime, response.WindSpeeds, response.LowestSpeedRpm, ...
        response.HighestSpeedRpm, response.PeakDelay, response.RecoveryTime, ...
        response.PitchAnglesDeg, response.LargestCommandDeg, response.LargestPitchRateDeg);
end

checks = checkPhysicalConsistency(simulation, ...
    getTurbineParameters(experiment.turbineConfig), ...
    getPitchActuatorParameters(experiment.actuatorConfig));
fprintf("  Physical consistency: %d of %d checks passed\n", nnz(checks.IsPassed), height(checks));
if ~all(checks.IsPassed)
    disp(checks(~checks.IsPassed, :));
end
end
