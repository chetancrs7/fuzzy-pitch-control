function filePath = saveSimulationResult(experiment, results, options)
%SAVESIMULATIONRESULT Store one simulation with everything needed to repeat it.
%   FILEPATH = SAVESIMULATIONRESULT(EXPERIMENT, RESULTS) writes
%
%     results/simulations/SCENARIO/SCENARIO_CONTROLLER_DATE_TIME.mat
%
%   and returns its path. An existing file is never replaced: a number is added
%   when the name is taken. The name ends in "_stopped" when the simulation did
%   not reach its end.
%
%   Optional name-value input:
%     Folder - Used instead of results/simulations.
%
%   The file contains four variables:
%     experiment - Structure from createExperiment: scenario, wind, start values,
%                  time step and the settings of controller, actuator and turbine.
%     results    - Structure from simulateExperiment.
%     signals    - Table from describeSignals with the unit of every signal.
%     metadata   - Identifier, date, MATLAB release and Git version.

arguments
    experiment (1,1) struct
    results (1,1) struct
    options.Folder (1,1) string = fullfile( ...
        fileparts(fileparts(fileparts(mfilename('fullpath')))), "results", "simulations")
end

validateExperiment(experiment);
validateResults(results);
if results.controllerName ~= experiment.controllerType
    error("fuzzyPitch:saveSimulationResult:wrongResults", ...
        "The experiment uses the %s controller, but the results belong to the %s controller.", ...
        experiment.controllerType, results.controllerName);
end

metadata = collectRunMetadata();
name = experiment.name + "_" + experiment.controllerType + "_" + ...
    string(metadata.createdAt, "yyyyMMdd_HHmmss");
if ~results.isComplete
    name = name + "_stopped";
end

folder = fullfile(options.Folder, experiment.name);
if ~isfolder(folder)
    mkdir(folder);
end
metadata.identifier = name;
number = 1;
while isfile(fullfile(folder, metadata.identifier + ".mat"))
    number = number + 1;
    metadata.identifier = name + "_" + number;
end

signals = describeSignals(experiment.controllerType);
filePath = fullfile(folder, metadata.identifier + ".mat");
save(filePath, "experiment", "results", "signals", "metadata");
end
