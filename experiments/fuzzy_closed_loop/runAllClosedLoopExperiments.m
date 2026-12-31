function runAllClosedLoopExperiments()
%RUNALLCLOSEDLOOPEXPERIMENTS Fuzzy control of the turbine in the closed loop.
%   Runs the four wind scenarios, then the checks that explain and test the
%   behaviour. Together they take a few minutes. Every script also runs alone.
%
%   From the project folder:
%     run("experiments/fuzzy_closed_loop/runAllClosedLoopExperiments.m")

originalFolder = cd(fileparts(mfilename('fullpath')));
restoreFolder = onCleanup(@() cd(originalFolder));

runWindScenarios();
runFallingTrendDiagnosis();
runWindRangeCheck();
runActuatorLagCheck();
runWindDropCheck();
runSwingingWindCheck();
runTimeStepCheck();
runSimulinkComparison();
end
