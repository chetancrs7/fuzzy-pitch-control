function results = simulatePitchActuator(actuator, requestedPitchRateDeg, duration, options)
%SIMULATEPITCHACTUATOR Pitch actuator response to requested pitch rates.
%   RESULTS = SIMULATEPITCHACTUATOR(ACTUATOR, REQUESTEDPITCHRATEDEG, DURATION)
%   simulates the actuator alone, without a controller or a turbine.
%
%   Inputs:
%     actuator - Structure from getPitchActuatorParameters.
%     requestedPitchRateDeg - Requested pitch rate (deg/s), as one number or
%                as a profile from createInputProfile. It is read once per
%                time step and held until the next one, as a digital
%                controller would do.
%     duration - Simulated time (s).
%
%   Optional name-value input:
%     InitialPitchAngle - (rad) Default: value from actuatorConfig.
%
%   RESULTS has one column vector per signal:
%     time (s), requestedPitchRateDeg (deg/s), pitchRate (rad/s),
%     pitchRateDeg (deg/s), pitchAngle (rad), pitchAngleDeg (deg),
%     isRateLimited and isAngleLimited.
%   The request is the one given at that time. All other signals are the
%   outcome of the step that ends at that time.

arguments
    actuator (1,1) struct
    requestedPitchRateDeg (1,1)
    duration (1,1) double {mustBeReal, mustBeFinite, mustBePositive}
    options.InitialPitchAngle (1,1) double = actuator.initialPitchAngle
end

if isnumeric(requestedPitchRateDeg)
    request = createInputProfile([0 duration], requestedPitchRateDeg * [1 1]);
elseif isstruct(requestedPitchRateDeg) && isfield(requestedPitchRateDeg, "valueAt")
    request = requestedPitchRateDeg;
else
    error("fuzzyPitch:simulatePitchActuator:invalidRequest", ...
        "The requested pitch rate must be a number or a profile from createInputProfile.");
end

time = (0:actuator.sampleTime:duration).';
if time(end) < duration
    time(end + 1) = duration;
end
sampleCount = numel(time);

results.time = time;
results.requestedPitchRateDeg = request.valueAt(time);
results.pitchRate = zeros(sampleCount, 1);
results.pitchAngle = zeros(sampleCount, 1);
results.isRateLimited = false(sampleCount, 1);
results.isAngleLimited = false(sampleCount, 1);

state = createPitchActuatorState(actuator, options.InitialPitchAngle);
results.pitchAngle(1) = state.pitchAngle;
for index = 2:sampleCount
    [state, status] = updatePitchActuator(actuator, state, ...
        results.requestedPitchRateDeg(index - 1), time(index) - time(index - 1));
    results.pitchRate(index) = state.pitchRate;
    results.pitchAngle(index) = state.pitchAngle;
    results.isRateLimited(index) = status.isRateLimited;
    results.isAngleLimited(index) = status.isAngleLimited;
end

results.pitchRateDeg = rad2deg(results.pitchRate);
results.pitchAngleDeg = rad2deg(results.pitchAngle);
end
