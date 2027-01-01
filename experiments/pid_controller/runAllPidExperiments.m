function runAllPidExperiments()
%RUNALLPIDEXPERIMENTS Tuning and behaviour of the PID baseline controller.
%   Calculates and simulates the tuning steps, runs the five wind scenarios and
%   checks the protections. No toolbox is needed. Every script also runs alone.
%
%   From the project folder:
%     run("experiments/pid_controller/runAllPidExperiments.m")

originalFolder = cd(fileparts(mfilename('fullpath')));
restoreFolder = onCleanup(@() cd(originalFolder));

runGainCalculation();
runTuningSteps();
runPidScenarios();
runDerivativeFilterCheck();
runAntiWindupCheck();
runPidRobustnessCheck();
end
