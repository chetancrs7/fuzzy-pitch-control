function runAllFuzzyDesignExperiments()
%RUNALLFUZZYDESIGNEXPERIMENTS Run everything behind the fuzzy system design.
%   The fuzzy system has no rules yet. These scripts show its membership
%   functions and the reasons for its scaling, not how well it controls.
%
%   From the project folder:
%     run("experiments/fuzzy_system_design/runAllFuzzyDesignExperiments.m")

originalFolder = cd(fileparts(mfilename('fullpath')));
restoreFolder = onCleanup(@() cd(originalFolder));

runScalingRationale();
runPitchDirectionCheck();
runMembershipFunctionPlots();
end
