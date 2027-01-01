function figurePath = saveExperimentOutput(name, figureHandle, data)
%SAVEEXPERIMENTOUTPUT Store a figure and the data that it shows.
%   FIGUREPATH = SAVEEXPERIMENTOUTPUT(NAME, FIGUREHANDLE, DATA) writes
%     results/figures/NAME.png     - the figure
%     results/simulations/NAME.mat - DATA and a structure called metadata
%
%   The metadata records the MATLAB release, the Git version, the time and the
%   settings of the turbine, actuator, controllers and simulation, so that a
%   result can be traced to its code.
%   The Git version ends in "-dirty" when the code had uncommitted changes.

arguments
    name (1,1) string
    figureHandle (1,1) matlab.ui.Figure
    data (1,1) struct
end

projectRoot = string(fileparts(fileparts(fileparts(mfilename('fullpath')))));
figurePath = fullfile(projectRoot, "results", "figures", name + ".png");
dataPath = fullfile(projectRoot, "results", "simulations", name + ".mat");

metadata.matlabRelease = "R" + version("-release");
metadata.gitVersion = readGitVersion(projectRoot);
metadata.createdAt = datetime("now");
metadata.turbineConfig = turbineConfig();
metadata.actuatorConfig = actuatorConfig();
metadata.fuzzyConfig = fuzzyConfig();
metadata.pidConfig = pidConfig();
metadata.simulationConfig = simulationConfig();

exportgraphics(figureHandle, figurePath, "Resolution", 150);
save(dataPath, "data", "metadata");
end

function gitVersion = readGitVersion(projectRoot)
%READGITVERSION Return the current commit, or "unknown" without Git.
[status, output] = system(sprintf('git -C "%s" describe --always --dirty', projectRoot));
if status == 0
    gitVersion = strip(string(output));
else
    gitVersion = "unknown";
end
end
