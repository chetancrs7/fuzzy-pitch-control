function runAllFuzzyDesignExperiments()
%RUNALLFUZZYDESIGNEXPERIMENTS Run everything behind the fuzzy system design.
%   These scripts show the membership functions and the reasons for the
%   scaling. The rules have their own scripts in experiments/fuzzy_rule_base.
%
%   From the project folder:
%     run("experiments/fuzzy_system_design/runAllFuzzyDesignExperiments.m")

originalFolder = cd(fileparts(mfilename('fullpath')));
restoreFolder = onCleanup(@() cd(originalFolder));

runScalingRationale();
runPitchDirectionCheck();
runMembershipFunctionPlots();
end
