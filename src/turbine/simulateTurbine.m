function results = simulateTurbine(turbine, windSpeed, pitchAngle, duration, options)
%SIMULATETURBINE Calculate rotor speed over time without a controller.
%   RESULTS = SIMULATETURBINE(TURBINE, WINDSPEED, PITCHANGLE, DURATION)
%   integrates the rotor dynamics from 0 to DURATION seconds. The blade pitch
%   angle is a prescribed input: nothing reacts to the rotor speed.
%
%   Inputs:
%     turbine    - Structure from getTurbineParameters.
%     windSpeed  - Wind speed (m/s), as one number for constant wind or as a
%                  profile from createInputProfile.
%     pitchAngle - Blade pitch angle (rad), as one number or a profile.
%     duration   - Simulated time (s).
%
%   Optional name-value inputs:
%     InitialRotorSpeed - (rad/s) Default: rated rotor speed.
%     Solver            - Structure in the format of turbineConfig().solver.
%
%   RESULTS has one column vector per signal:
%     time, windSpeed, pitchAngle (rad), rotorSpeed (rad/s), rotorSpeedRpm,
%     tipSpeedRatio, powerCoefficient, aerodynamicPower (W),
%     aerodynamicTorque (N*m), generatorTorque (N*m), electricalPower (W) and
%     angularAcceleration (rad/s^2).
%   Torques belong to the low-speed shaft. RESULTS.isComplete is false when
%   the simulation stopped early because the tip-speed ratio left the power
%   coefficient table, where the model has no aerodynamic data.

arguments
    turbine (1,1) struct
    windSpeed (1,1)
    pitchAngle (1,1)
    duration (1,1) double {mustBeFinite, mustBePositive}
    options.InitialRotorSpeed (1,1) double {mustBeFinite, mustBePositive} = ...
        turbine.ratedRotorSpeed
    options.Solver (1,1) struct = turbineConfig().solver
end

solver = options.Solver;
windSpeed = convertToProfile(windSpeed, duration);
pitchAngle = convertToProfile(pitchAngle, duration);
checkInputs(turbine, windSpeed, pitchAngle);

initialAerodynamics = calculateAerodynamics(turbine, windSpeed.valueAt(0), ...
    options.InitialRotorSpeed, pitchAngle.valueAt(0));
if ~initialAerodynamics.isWithinTable
    error("fuzzyPitch:simulateTurbine:initialStateOutOfRange", ...
        "The initial tip-speed ratio of %.2f is outside the table range %.1f to %.1f.", ...
        initialAerodynamics.tipSpeedRatio, ...
        turbine.rotorPerformance.minTipSpeedRatio, ...
        turbine.rotorPerformance.maxTipSpeedRatio);
end

outputTime = (0:solver.outputTimeStep:duration).';
if outputTime(end) < duration
    outputTime(end + 1) = duration;
end

% ode45 suits this problem: it has one smooth state that changes over
% seconds, so it is not stiff. The step limit keeps the solver from jumping
% over short changes in the wind, which it cannot see coming.
solverOptions = odeset("RelTol", solver.relativeTolerance, ...
    "AbsTol", solver.absoluteTolerance, "MaxStep", solver.maxStep, ...
    "Events", @(time, rotorSpeed) detectTableExit(time, rotorSpeed, turbine, windSpeed));
derivative = @(time, rotorSpeed) calculateDerivative( ...
    time, rotorSpeed, turbine, windSpeed, pitchAngle);
[time, rotorSpeed, exitTime] = ode45(derivative, outputTime, ...
    options.InitialRotorSpeed, solverOptions);

results = collectResults(turbine, windSpeed, pitchAngle, time, rotorSpeed);
results.isComplete = isempty(exitTime);
if ~results.isComplete
    warning("fuzzyPitch:simulateTurbine:leftTable", ...
        "The simulation stopped after %.1f of %.1f s at %.1f rpm, because the " + ...
        "tip-speed ratio left the power coefficient table.", ...
        time(end), duration, results.rotorSpeedRpm(end));
end
end

function profile = convertToProfile(input, duration)
%CONVERTTOPROFILE Accept one number or a profile from createInputProfile.
if isstruct(input) && isfield(input, "valueAt")
    profile = input;
elseif isnumeric(input)
    profile = createInputProfile([0; duration], [input; input]);
else
    error("fuzzyPitch:simulateTurbine:invalidInput", ...
        "Wind speed and pitch angle must be a number or a profile from createInputProfile.");
end
end

function checkInputs(turbine, windSpeed, pitchAngle)
%CHECKINPUTS Reject impossible inputs before the simulation starts.
%   Interpolation never leaves the range of the given points, so it is
%   enough to check the points themselves.
if any(windSpeed.values <= 0)
    error("fuzzyPitch:simulateTurbine:invalidWindSpeed", ...
        "Every wind speed must be more than zero.");
end
if any(pitchAngle.values < turbine.minPitchAngle | pitchAngle.values > turbine.maxPitchAngle)
    error("fuzzyPitch:simulateTurbine:invalidPitchAngle", ...
        "The pitch angle must be between %.1f and %.1f degrees.", ...
        rad2deg(turbine.minPitchAngle), rad2deg(turbine.maxPitchAngle));
end
end

function angularAcceleration = calculateDerivative(time, rotorSpeed, turbine, windSpeed, pitchAngle)
%CALCULATEDERIVATIVE Rotor acceleration at one moment, as the solver needs it.
aerodynamics = calculateAerodynamics(turbine, windSpeed.valueAt(time), ...
    rotorSpeed, pitchAngle.valueAt(time));
angularAcceleration = calculateRotorAcceleration(turbine, ...
    aerodynamics.torque, turbine.generatorTorque, rotorSpeed);
end

function [distance, isTerminal, direction] = detectTableExit(time, rotorSpeed, turbine, windSpeed)
%DETECTTABLEEXIT Stop when the tip-speed ratio leaves the table.
%   The solver stops when a distance to either edge falls to zero.
tipSpeedRatio = calculateTipSpeedRatio(rotorSpeed, windSpeed.valueAt(time), turbine.rotorRadius);
distance = [tipSpeedRatio - turbine.rotorPerformance.minTipSpeedRatio; ...
    turbine.rotorPerformance.maxTipSpeedRatio - tipSpeedRatio];
isTerminal = [1; 1];
direction = [-1; -1];
end

function results = collectResults(turbine, windSpeed, pitchAngle, time, rotorSpeed)
%COLLECTRESULTS Calculate every signal from the simulated rotor speed.
results.time = time;
results.windSpeed = windSpeed.valueAt(time);
results.pitchAngle = pitchAngle.valueAt(time);
results.rotorSpeed = rotorSpeed;
results.rotorSpeedRpm = rotorSpeed * 60 / (2 * pi);

aerodynamics = calculateAerodynamics(turbine, results.windSpeed, rotorSpeed, results.pitchAngle);
results.tipSpeedRatio = aerodynamics.tipSpeedRatio;
results.powerCoefficient = aerodynamics.powerCoefficient;
results.aerodynamicPower = aerodynamics.power;
results.aerodynamicTorque = aerodynamics.torque;
results.generatorTorque = repmat(turbine.generatorTorque, size(time));
results.electricalPower = turbine.generatorEfficiency * results.generatorTorque .* rotorSpeed;
results.angularAcceleration = calculateRotorAcceleration(turbine, ...
    results.aerodynamicTorque, results.generatorTorque, rotorSpeed);

for name = string(fieldnames(results)).'
    if ~all(isfinite(results.(name)))
        error("fuzzyPitch:simulateTurbine:nonFiniteResult", ...
            "The simulated signal %s contains NaN or Inf.", name);
    end
end
end
