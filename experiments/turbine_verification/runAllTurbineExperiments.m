function runAllTurbineExperiments()
%RUNALLTURBINEEXPERIMENTS Run every turbine verification experiment.
%   These experiments check the behaviour of the turbine model. They contain
%   no controller, so nothing regulates rotor speed or power.
%
%   From the project folder:
%     run("experiments/turbine_verification/runAllTurbineExperiments.m")

originalFolder = cd(fileparts(mfilename('fullpath')));
restoreFolder = onCleanup(@() cd(originalFolder));

runConstantWindExperiment();
runWindStepExperiment();
runWindRampExperiment();
runPitchVariationExperiment();
runOperatingPointComparison();
end
