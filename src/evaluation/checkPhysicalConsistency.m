function checks = checkPhysicalConsistency(results, turbine, actuator)
%CHECKPHYSICALCONSISTENCY Does a simulation obey its own physical laws?
%   CHECKS = CHECKPHYSICALCONSISTENCY(RESULTS, TURBINE, ACTUATOR) examines the
%   recorded signals of simulateClosedLoop and returns a table with one row per
%   check and the columns Check, Value, Limit, Unit and IsPassed. A check passes
%   when its value does not exceed its limit.
%
%   A failed check means an error in the simulation. A controller that regulates
%   badly still passes, because the checks do not judge the rotor speed.

arguments
    results (1,1) struct
    turbine (1,1) struct
    actuator (1,1) struct
end

time = results.time;
rotorSpeed = results.rotorSpeed;

% The energy that flows into the rotor and does not leave it must appear as
% kinetic energy. The sum treats a sudden wind change as a change within one
% step, which explains a mismatch of about 0.05 % for each of them.
surplusPower = results.aerodynamicPower - results.generatorTorque .* rotorSpeed - ...
    turbine.rotorDamping * rotorSpeed .^ 2;
kineticEnergy = turbine.drivetrainInertia / 2 * rotorSpeed .^ 2;
energyMismatch = cumtrapz(time, surplusPower) - (kineticEnergy - kineticEnergy(1));

torqueMismatch = turbine.drivetrainInertia * results.angularAcceleration - ...
    (results.aerodynamicTorque - results.generatorTorque - turbine.rotorDamping * rotorSpeed);

angleExcess = max(actuator.minPitchAngle - results.pitchAngle, ...
    results.pitchAngle - actuator.maxPitchAngle);
pitchSpeed = abs(diff(results.pitchAngle)) ./ diff(time);

% The pitch rate may only approach the command that the actuator can follow.
% At an angle limit, the blades stop whatever the command says.
highestRateDeg = rad2deg(actuator.maxPitchRate);
possibleCommand = min(max(results.pitchRateCommandDeg, -highestRateDeg), highestRateDeg);
wrongMovement = -diff(results.pitchRateDeg) .* ...
    sign(possibleCommand(1:end - 1) - results.pitchRateDeg(1:end - 1));
wrongMovement(results.isAngleLimited(2:end)) = 0;

rounding = 1e-9;
rows = { ...
    "Energy balance of the rotor", 100 * max(abs(energyMismatch)) / kineticEnergy(1), 0.5, "%"
    "Torque balance of the rotor", 100 * max(abs(torqueMismatch)) / turbine.generatorTorque, rounding, "%"
    "Power coefficient (Betz limit)", max(results.powerCoefficient), 16 / 27, "-"
    "Fastest recorded pitch rate", max(abs(results.pitchRateDeg)), highestRateDeg + rounding, "deg/s"
    "Fastest change of the pitch angle", rad2deg(max(pitchSpeed)), highestRateDeg + 1e-6, "deg/s"
    "Pitch angle outside its limits", max(0, rad2deg(max(angleExcess))), rounding, "deg"
    "Pitch rate moving away from the command", max(0, max(wrongMovement)), rounding, "deg/s"};
checks = cell2table(rows, "VariableNames", ["Check", "Value", "Limit", "Unit"]);
checks.IsPassed = checks.Value <= checks.Limit;
end
