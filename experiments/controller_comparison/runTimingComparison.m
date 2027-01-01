% How much calculation does each controller need?
%
% Measures two times for each configuration, in 60 s of turbulent wind:
%   1. One controller update, from the speed to the command.
%   2. The complete simulation with turbine, actuator and sensor.
% Every measurement is repeated ten times. The configurations take turns, so that a
% slow moment of the computer affects all of them. The first round is not counted,
% because MATLAB compiles the code in it. Nothing else should run at the same time.
%
% Output: results/tables/comparison_computation.csv. About two minutes.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

settings = comparisonConfig();
configurations = settings.configurations;
item = settings.cases([settings.cases.name] == "turbulence_20");
item.scenario.duration = 60; % s
repeatCount = 10;
experiments = createComparisonExperiments(item, configurations, item.seeds(1));

updateTimes = zeros(repeatCount + 1, numel(configurations));
simulationTimes = zeros(repeatCount + 1, numel(configurations));
for repetition = 1:repeatCount + 1
    for index = circshift(1:numel(configurations), repetition)
        clock = tic;
        results = simulateExperiment(experiments(index));
        simulationTimes(repetition, index) = toc(clock);
        updateTimes(repetition, index) = measureControllerTime(experiments(index), results, 1);
    end
end
updateTimes = 1000 * updateTimes(2:end, :);
simulationTimes = simulationTimes(2:end, :);

timeStep = 1000 * experiments(1).timeStep;
computation = table([configurations.name].', repmat(repeatCount, numel(configurations), 1), ...
    median(updateTimes).', min(updateTimes).', max(updateTimes).', ...
    100 * median(updateTimes).' / timeStep, mean(simulationTimes).', std(simulationTimes).', ...
    item.scenario.duration ./ mean(simulationTimes).', ...
    'VariableNames', ["Configuration", "Repetitions", "UpdateMedian", "UpdateMinimum", ...
    "UpdateMaximum", "ShareOfTimeStep", "SimulationMean", "SimulationSpread", "FasterThanRealTime"]);
computation.Properties.VariableUnits = ["", "", "ms", "ms", "ms", "%", "s", "s", "times"];
disp(computation);
fprintf("One time step is %.1f ms. MATLAB %s on %s.\n", timeStep, "R" + version("-release"), computer);
saveResultTable("comparison_computation", computation);
