function results = simulateClosedLoop(turbine, actuator, controller, wind, duration, options)
%SIMULATECLOSEDLOOP Turbine, pitch actuator and controller in a feedback loop.
%   RESULTS = SIMULATECLOSEDLOOP(TURBINE, ACTUATOR, CONTROLLER, WIND, DURATION)
%   simulates the time from 0 to DURATION seconds.
%
%   Inputs:
%     turbine    - Structure from getTurbineParameters.
%     actuator   - Structure from getPitchActuatorParameters.
%     controller - Structure with the fields name, initialState and update, for
%                  example from createController.
%     wind       - Profile from createWindProfile or createInputProfile (m/s).
%     duration   - Simulated time (s).
%
%   Optional name-value inputs:
%     TimeStep            - Time between controller updates (s). Default: value
%                           from simulationConfig.
%     ReferenceRotorSpeed - Speed to hold (rad/s). Default: rated speed.
%     InitialRotorSpeed   - (rad/s) Default: rated speed.
%     InitialPitchAngle   - (rad) Default: the angle that balances the initial
%                           wind at rated speed.
%
%   In every time step, the controller first reads the current rotor speed. Its
%   command is held while the actuator and the rotor move together to the next
%   moment. Nothing in the loop uses an outdated value. When the wind changes
%   suddenly between two updates, the motion is calculated in two parts.
%
%   RESULTS has one column vector per signal. Row k of every signal belongs to
%   results.time(k), from the initial state to the last moment:
%     - all signals of collectTurbineSignals
%     - referenceRotorSpeed (rad/s), referenceRotorSpeedRpm, speedError (rad/s)
%     - controllerOutputDeg (deg/s): command before the limit of the controller
%     - pitchRateCommandDeg (deg/s): calculated at this moment, applied after it
%     - pitchAngleDeg (deg), pitchRateDeg (deg/s): actual motion of the blades
%     - isRateLimited, isAngleLimited: status of the step that ends here
%     - controller: structure with everything the controller remembers
%   RESULTS.isComplete is false when the simulation stopped early, because the
%   turbine left the range of the power coefficient table. RESULTS.stopReason
%   says why.

arguments
    turbine (1,1) struct
    actuator (1,1) struct
    controller (1,1) struct
    wind (1,1) struct
    duration (1,1) double {mustBeReal, mustBeFinite, mustBePositive}
    options.TimeStep (1,1) double {mustBeReal, mustBeFinite, mustBePositive} = ...
        simulationConfig().timeStep
    options.ReferenceRotorSpeed (1,1) double {mustBeReal, mustBeFinite, mustBePositive} = ...
        turbine.ratedRotorSpeed
    options.InitialRotorSpeed (1,1) double {mustBeReal, mustBeFinite, mustBePositive} = ...
        turbine.ratedRotorSpeed
    options.InitialPitchAngle double {mustBeScalarOrEmpty, mustBeReal, mustBeFinite} = []
end

checkWindAndController(wind, controller);
if options.TimeStep > duration
    error("fuzzyPitch:simulateClosedLoop:timeStepTooLong", ...
        "The time step of %g s is longer than the simulated time of %g s.", ...
        options.TimeStep, duration);
end
if isempty(options.InitialPitchAngle)
    options.InitialPitchAngle = findSteadyPitchAngle(turbine, wind.valueAt(0));
end

time = createTimeVector(duration, options.TimeStep);
windSpeed = wind.valueAt(time);
sampleCount = numel(time);

rotorSpeed = zeros(sampleCount, 1);
pitchAngle = zeros(sampleCount, 1);
pitchRate = zeros(sampleCount, 1);
pitchRateCommandDeg = zeros(sampleCount, 1);
isRateLimited = false(sampleCount, 1);
isAngleLimited = false(sampleCount, 1);
controllerStates = repmat(controller.initialState, sampleCount, 1);

rotorSpeed(1) = options.InitialRotorSpeed;
actuatorState = createPitchActuatorState(actuator, options.InitialPitchAngle);
pitchAngle(1) = actuatorState.pitchAngle;
controllerState = controller.initialState;

stopReason = findStopReason(turbine, windSpeed(1), rotorSpeed(1), pitchAngle(1));
if stopReason ~= ""
    error("fuzzyPitch:simulateClosedLoop:initialStateOutOfRange", ...
        "The simulation cannot start: %s", stopReason);
end

lastIndex = sampleCount;
for index = 1:sampleCount
    [controllerState, command] = controller.update( ...
        controllerState, rotorSpeed(index), options.ReferenceRotorSpeed, time(index));
    checkCommand(command, controller.name, time(index));
    pitchRateCommandDeg(index) = command;
    controllerStates(index) = controllerState;
    if index == sampleCount
        break
    end

    [nextRotorSpeed, actuatorState, status, stopReason] = moveToNextUpdate(turbine, actuator, ...
        wind, time(index), time(index + 1), rotorSpeed(index), actuatorState, command);
    if stopReason ~= ""
        lastIndex = index;
        warning("fuzzyPitch:simulateClosedLoop:leftTable", ...
            "The simulation stopped after %.1f of %.1f s: %s", time(index), duration, stopReason);
        break
    end

    rotorSpeed(index + 1) = nextRotorSpeed;
    pitchAngle(index + 1) = actuatorState.pitchAngle;
    pitchRate(index + 1) = actuatorState.pitchRate;
    isRateLimited(index + 1) = status.isRateLimited;
    isAngleLimited(index + 1) = status.isAngleLimited;
end

rows = 1:lastIndex;
results = collectTurbineSignals(turbine, time(rows), windSpeed(rows), ...
    pitchAngle(rows), rotorSpeed(rows));
results.referenceRotorSpeed = repmat(options.ReferenceRotorSpeed, lastIndex, 1);
results.referenceRotorSpeedRpm = results.referenceRotorSpeed * 60 / (2 * pi);
results.speedError = results.rotorSpeed - results.referenceRotorSpeed;
results.pitchRateCommandDeg = pitchRateCommandDeg(rows);
results.pitchAngleDeg = rad2deg(results.pitchAngle);
results.pitchRateDeg = rad2deg(pitchRate(rows));
results.isRateLimited = isRateLimited(rows);
results.isAngleLimited = isAngleLimited(rows);
results.controller = convertToColumns(controllerStates(rows));
% Only a controller with its own limit has a second value.
results.controllerOutputDeg = results.pitchRateCommandDeg;
if isfield(results.controller, "unlimitedCommandDeg")
    results.controllerOutputDeg = results.controller.unlimitedCommandDeg;
end
results.controllerName = controller.name;
results.isComplete = lastIndex == sampleCount;
results.stopReason = stopReason;
end

function checkWindAndController(wind, controller)
%CHECKWINDANDCONTROLLER Reject unusable structures before the simulation starts.
%   Interpolation never leaves the range of the given points, so it is enough
%   to check the wind speeds of the points themselves.
if ~all(isfield(wind, ["valueAt", "time", "values"])) || any(wind.values <= 0)
    error("fuzzyPitch:simulateClosedLoop:invalidWind", ...
        "The wind must be a profile from createWindProfile with speeds above zero.");
end
if ~all(isfield(controller, ["name", "initialState", "update"]))
    error("fuzzyPitch:simulateClosedLoop:invalidController", ...
        "The controller needs the fields name, initialState and update.");
end
end

function checkCommand(command, controllerName, time)
%CHECKCOMMAND Say which controller failed and when, before the error spreads.
if ~(isnumeric(command) && isscalar(command) && isreal(command) && isfinite(command))
    error("fuzzyPitch:simulateClosedLoop:invalidCommand", ...
        "The ""%s"" controller did not return one finite pitch rate at %.4f s.", ...
        controllerName, time);
end
end

function [rotorSpeed, actuatorState, status, stopReason] = moveToNextUpdate(turbine, actuator, ...
    wind, startTime, endTime, rotorSpeed, actuatorState, command)
%MOVETONEXTUPDATE Motion of blades and rotor while the command stays the same.
%   The midpoint method is accurate only while the wind changes smoothly. The
%   step is therefore divided wherever the wind profile jumps or bends.
isInside = wind.time > startTime & wind.time < endTime;
partStarts = [startTime; wind.time(isInside)];
partEnds = [wind.time(isInside); endTime];

status = struct("isRateLimited", false, "isAngleLimited", false);
for part = 1:numel(partEnds)
    % The command is constant, so the actuator has an exact solution for the
    % middle and the end of the part.
    timeStep = partEnds(part) - partStarts(part);
    startAngle = actuatorState.pitchAngle;
    middleState = updatePitchActuator(actuator, actuatorState, command, timeStep / 2);
    [actuatorState, partStatus] = updatePitchActuator(actuator, actuatorState, command, timeStep);
    status.isRateLimited = partStatus.isRateLimited;
    status.isAngleLimited = status.isAngleLimited || partStatus.isAngleLimited;

    % Midpoint method: estimate the state in the middle, and use the
    % acceleration found there for the whole part.
    middleWindSpeed = wind.valueAt(partStarts(part) + timeStep / 2);
    middleRotorSpeed = rotorSpeed + timeStep / 2 * calculateAcceleration( ...
        turbine, wind.valueAt(partStarts(part)), rotorSpeed, startAngle);
    stopReason = findStopReason(turbine, middleWindSpeed, middleRotorSpeed, middleState.pitchAngle);
    if stopReason ~= ""
        return
    end
    rotorSpeed = rotorSpeed + timeStep * calculateAcceleration( ...
        turbine, middleWindSpeed, middleRotorSpeed, middleState.pitchAngle);
    stopReason = findStopReason(turbine, wind.valueAt(partEnds(part)), rotorSpeed, ...
        actuatorState.pitchAngle);
    if stopReason ~= ""
        return
    end
end
end

function time = createTimeVector(duration, timeStep)
%CREATETIMEVECTOR Evenly spaced times from 0 to exactly the duration.
%   The last step is shorter when the duration is not a multiple of the step.
%   A remainder that is only a rounding error must not become a step of its
%   own: the controller divides by the step, which would magnify the error.
time = (0:timeStep:duration).';
if duration - time(end) > 1e-6 * timeStep
    time(end + 1) = duration;
else
    time(end) = duration;
end
end

function angularAcceleration = calculateAcceleration(turbine, windSpeed, rotorSpeed, pitchAngle)
%CALCULATEACCELERATION Rotor acceleration at one moment (rad/s^2).
aerodynamics = calculateAerodynamics(turbine, windSpeed, rotorSpeed, pitchAngle);
angularAcceleration = calculateRotorAcceleration(turbine, ...
    aerodynamics.torque, turbine.generatorTorque, rotorSpeed);
end

function reason = findStopReason(turbine, windSpeed, rotorSpeed, pitchAngle)
%FINDSTOPREASON Explain why the table has no data for a state, or return "".
%   The actuator can turn the blades to 90 degrees, but the table ends at 30.
table = turbine.rotorPerformance;
tipSpeedRatio = calculateTipSpeedRatio(max(rotorSpeed, 0), windSpeed, turbine.rotorRadius);
reason = "";
if pitchAngle < table.minPitchAngle || pitchAngle > table.maxPitchAngle
    reason = sprintf("the pitch angle of %.1f degrees is outside the aerodynamic data.", ...
        rad2deg(pitchAngle));
elseif tipSpeedRatio < table.minTipSpeedRatio
    reason = sprintf("the rotor turns too slowly for the aerodynamic data " + ...
        "(tip-speed ratio %.1f).", tipSpeedRatio);
elseif tipSpeedRatio > table.maxTipSpeedRatio
    reason = sprintf("the rotor turns too fast for the aerodynamic data " + ...
        "(tip-speed ratio %.1f).", tipSpeedRatio);
end
end

function columns = convertToColumns(states)
%CONVERTTOCOLUMNS Turn an array of structures into one column per field.
columns = struct();
for name = string(fieldnames(states)).'
    columns.(name) = vertcat(states.(name));
end
end
