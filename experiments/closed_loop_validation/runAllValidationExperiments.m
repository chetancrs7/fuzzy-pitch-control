function runAllValidationExperiments()
%RUNALLVALIDATIONEXPERIMENTS Scenarios and checks of the simulation framework.
%   Simulates the five scenarios with both controllers, then examines the
%   numerical method and the physical behaviour. Fuzzy Logic Toolbox is needed.
%   Every script also runs alone.
%
%   From the project folder:
%     run("experiments/closed_loop_validation/runAllValidationExperiments.m")

originalFolder = cd(fileparts(mfilename('fullpath')));
restoreFolder = onCleanup(@() cd(originalFolder));

runScenarios();
runNumericalChecks();
runPhysicalChecks();
end
