function runAllOptimisationExperiments()
%RUNALLOPTIMISATIONEXPERIMENTS Repeat the complete controller tuning.
%   docs/controller_design/optimisation_methodology.md explains the procedure. The
%   searches need about two hours. Nothing here changes pidConfig, fuzzyConfig or the
%   tuned configurations. The figures and the weight check use the stored searches. The
%   last three steps use the tuned configurations of the project.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

originalFolder = cd(fileparts(mfilename('fullpath')));
restoreFolder = onCleanup(@() cd(originalFolder));

for script = ["runBaselineRecords", "runPidOptimisation", "runFuzzyScalingOptimisation", ...
        "runFuzzyShapeOptimisation", "runSearchRepetition", "runSearchFigures", ...
        "runWeightSensitivity", "runParameterInfluence", "runOptimisationValidation", ...
        "runTunedRobustnessCheck"]
    run(script + ".m");
end
end
