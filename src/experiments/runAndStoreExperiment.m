function [results, files] = runAndStoreExperiment(experiment)
%RUNANDSTOREEXPERIMENT Simulate one experiment, store it and draw its figure.
%   [RESULTS, FILES] = RUNANDSTOREEXPERIMENT(EXPERIMENT) takes a structure from
%   createExperiment and writes
%     FILES.data   - results/simulations/NAME/NAME_CONTROLLER_DATE_TIME.mat with the
%                    complete experiment and every signal. Never replaces a file.
%     FILES.figure - results/figures/NAME_CONTROLLER_overview.png
%     FILES.detail - results/figures/NAME_CONTROLLER_detail.png with five seconds of
%                    it, when random errors make the overview too dense. Empty
%                    otherwise.
%
%   Example:
%     results = runAndStoreExperiment(createExperiment("sensor_noise", "pid"));

arguments
    experiment (1,1) struct
end

results = simulateExperiment(experiment);
files.data = saveSimulationResult(experiment, results);

figureTitle = experiment.title + ", " + ...
    replace(experiment.controllerType, "pid", "PID") + " controller";
figureName = experiment.name + "_" + experiment.controllerType;
isDisturbed = any(results.turbulenceIntensity > 0) || any(results.measurementError ~= 0);
if isDisturbed
    figureHandle = plotDisturbanceResults(results, figureTitle);
else
    figureHandle = plotClosedLoopResults(results, figureTitle);
end
files.figure = saveProjectFigure(figureName + "_overview", figureHandle);
close(figureHandle);

files.detail = "";
if any(results.sensorNoise ~= 0) && results.time(end) >= 65
    figureHandle = plotDisturbanceResults(results, figureTitle + " (detail)", TimeRange=[60 65]);
    files.detail = saveProjectFigure(figureName + "_detail", figureHandle);
    close(figureHandle);
end
end
