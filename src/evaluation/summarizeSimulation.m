function summary = summarizeSimulation(experiment, results, timeRange)
%SUMMARIZESIMULATION Describe one simulation with a few numbers.
%   SUMMARY = SUMMARIZESIMULATION(EXPERIMENT, RESULTS) returns a table with one
%   row. It covers the time from 20 s to the end, because the first seconds show
%   the reaction to the start values.
%   SUMMARY = SUMMARIZESIMULATION(EXPERIMENT, RESULTS, TIMERANGE) uses the time
%   from TIMERANGE(1) to TIMERANGE(2) in seconds.
%
%   "Spread" is the standard deviation. Columns:
%     Experiment, Controller
%     MeanSpeed, SpeedSpread, LowestSpeed, HighestSpeed - Actual rotor speed (rpm).
%     MeanError, ErrorSpread - Speed that the controller receives minus actual
%                     speed (rpm).
%     CommandSpread - Pitch-rate command (deg/s).
%     BladeTravel   - Distance that the blades turn, in both directions, per
%                     minute (deg/min).
%     LimitShare    - Share of the time in which the command is at or above the
%                     fastest pitch rate of the actuator (%).
%     MeanPower, PowerSpread - Electrical power (MW).
%
%   These numbers describe one simulation. They do not rate a controller.

arguments
    experiment (1,1) struct
    results (1,1) struct
    timeRange (1,2) double {mustBeNonnegative} = [20 Inf]
end

isUsed = results.time >= timeRange(1) & results.time <= timeRange(2);
if nnz(isUsed) < 2
    error("fuzzyPitch:summarizeSimulation:emptyRange", ...
        "The simulation has no data between %g and %g s.", timeRange(1), timeRange(2));
end

time = results.time(isUsed);
speed = results.rotorSpeedRpm(isUsed);
measurementError = results.measurementError(isUsed) * 60 / (2 * pi);
command = results.pitchRateCommandDeg(isUsed);
power = results.electricalPower(isUsed) * 1e-6;
travel = sum(abs(diff(results.pitchAngleDeg(isUsed)))) / (time(end) - time(1)) * 60;
% The PID controller limits its own command to the fastest rate, so the command
% reaches this value without exceeding it.
fastestRate = experiment.actuatorConfig.reference.maxPitchRateDeg;
limitShare = 100 * mean(abs(command) >= fastestRate * (1 - 1e-9));

summary = table(experiment.name, experiment.controllerType, ...
    mean(speed), std(speed), min(speed), max(speed), ...
    mean(measurementError), std(measurementError), ...
    std(command), travel, limitShare, mean(power), std(power), ...
    'VariableNames', ["Experiment", "Controller", ...
    "MeanSpeed", "SpeedSpread", "LowestSpeed", "HighestSpeed", ...
    "MeanError", "ErrorSpread", "CommandSpread", "BladeTravel", "LimitShare", ...
    "MeanPower", "PowerSpread"]);
summary.Properties.VariableUnits = ["", "", repmat("rpm", 1, 6), "deg/s", "deg/min", "%", "MW", "MW"];
end
