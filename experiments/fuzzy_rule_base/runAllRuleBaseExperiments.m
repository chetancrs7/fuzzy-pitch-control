function runAllRuleBaseExperiments()
%RUNALLRULEBASEEXPERIMENTS Evaluate the fuzzy rules and draw all figures.
%   These scripts give the fuzzy system single inputs. The turbine does not
%   react, so they do not show how well the controller regulates the speed.
%
%   From the project folder:
%     run("experiments/fuzzy_rule_base/runAllRuleBaseExperiments.m")

experimentFolder = fileparts(mfilename('fullpath'));
originalFolder = cd(experimentFolder);
restoreFolder = onCleanup(@() cd(originalFolder));

runRuleTableExperiment();
runSpecialCasesExperiment();
runControlSurfaceExperiment();
runInferenceExamples();
runReactionStrengthExperiment();

cd(fullfile(experimentFolder, "..", "fuzzy_system_design"));
runMembershipFunctionPlots();
end
