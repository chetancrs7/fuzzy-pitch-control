function runAllActuatorExperiments()
%RUNALLACTUATOREXPERIMENTS Run every pitch actuator experiment.
%   These experiments check the actuator alone. They contain no controller
%   and no turbine, so they say nothing about rotor speed or power.
%
%   From the project folder:
%     run("experiments/actuator_verification/runAllActuatorExperiments.m")

originalFolder = cd(fileparts(mfilename('fullpath')));
restoreFolder = onCleanup(@() cd(originalFolder));

runConstantRateExperiment();
runRateSaturationExperiment();
runAngleSaturationExperiment();
runChangingRequestExperiment();
runStepResponseExperiment();
end
