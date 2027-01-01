function figurePath = saveExperimentOutput(name, figureHandle, data)
%SAVEEXPERIMENTOUTPUT Store a figure and the data that it shows.
%   FIGUREPATH = SAVEEXPERIMENTOUTPUT(NAME, FIGUREHANDLE, DATA) writes
%     results/figures/NAME.png     - the figure
%     results/simulations/NAME.mat - DATA and a structure called metadata
%   Both replace the files of an earlier run. Use saveSimulationResult to keep
%   every closed-loop simulation.
%
%   The metadata records the MATLAB release, the Git version, the time and the
%   settings of the turbine, actuator, controllers, disturbances and simulation,
%   so that a result can be traced to its code.

arguments
    name (1,1) string
    figureHandle (1,1) matlab.ui.Figure
    data (1,1) struct
end

figurePath = saveProjectFigure(name, figureHandle);

metadata = collectRunMetadata();
metadata.turbineConfig = turbineConfig();
metadata.actuatorConfig = actuatorConfig();
metadata.fuzzyConfig = fuzzyConfig();
metadata.pidConfig = pidConfig();
metadata.simulationConfig = simulationConfig();
metadata.disturbanceConfig = disturbanceConfig();
metadata.experimentConfig = experimentConfig();

projectRoot = string(fileparts(fileparts(fileparts(mfilename('fullpath')))));
save(fullfile(projectRoot, "results", "simulations", name + ".mat"), "data", "metadata");
end
