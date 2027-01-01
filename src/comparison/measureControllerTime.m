function updateTimes = measureControllerTime(experiment, results, repeatCount)
%MEASURECONTROLLERTIME Calculation time of one controller update (s).
%   UPDATETIMES = MEASURECONTROLLERTIME(EXPERIMENT, RESULTS, REPEATCOUNT) gives the
%   controller once more all measurements that RESULTS contains, without turbine,
%   actuator and sensor, and measures the time. The result is a column with the mean
%   time per update for each of the REPEATCOUNT repetitions.
%
%   The numbers depend on the computer, on the MATLAB release and on everything else
%   that runs at the same time. They compare the two programs of this project and say
%   little about the time that a controller needs on the hardware of a turbine.

arguments
    experiment (1,1) struct
    results (1,1) struct
    repeatCount (1,1) double {mustBeInteger, mustBePositive} = 5
end

controller = createController(experiment.controllerType, experiment.controllerConfig, ...
    experiment.actuatorConfig);
time = results.time;
rotorSpeed = results.filteredRotorSpeed;
referenceRotorSpeed = results.referenceRotorSpeed;
updateTimes = zeros(repeatCount, 1);
for repetition = 1:repeatCount
    state = controller.initialState;
    clock = tic;
    for index = 1:numel(time)
        state = controller.update(state, rotorSpeed(index), referenceRotorSpeed(index), time(index));
    end
    updateTimes(repetition) = toc(clock) / numel(time);
end
end
