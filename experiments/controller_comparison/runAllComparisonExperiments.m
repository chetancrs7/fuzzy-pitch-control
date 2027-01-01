function runAllComparisonExperiments()
%RUNALLCOMPARISONEXPERIMENTS Repeat the complete comparison of the controllers.
%   docs/validation/controller_comparison_methodology.md explains the design. All
%   parts together need about two hours. The four scripts with simulations
%   are independent of each other, so separate MATLAB sessions can share them. Report and
%   cause analysis must come last, and the timing needs an otherwise idle computer.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

originalFolder = cd(fileparts(mfilename('fullpath')));
restoreFolder = onCleanup(@() cd(originalFolder));

for script = ["runDeterministicComparisons", "runTurbulenceComparison", "runNoiseComparison", ...
        "runCombinedComparison", "runTimingComparison", "runComparisonReport", "runCauseAnalysis"]
    run(script + ".m");
end
end
