function linear = linearizeTurbine(turbine, windSpeed)
%LINEARIZETURBINE Simple description of the rotor for small deviations.
%   LINEAR = LINEARIZETURBINE(TURBINE, WINDSPEED) describes how the rotor
%   reacts close to its balance at rated speed, for one or more wind speeds
%   (m/s). With the speed error e and the deviation of the pitch angle from its
%   balance, both small:
%
%     de/dt = -selfCorrection * e - pitchEffect * pitchDeviation
%
%   LINEAR has these fields, each with the size of WINDSPEED:
%     windSpeed      - (m/s)
%     pitchAngle     - Angle that balances the turbine (rad).
%     selfCorrection - How strongly the rotor corrects itself (1/s). Its inverse
%                      is the time constant of the uncontrolled rotor (s).
%     pitchEffect    - How strongly the pitch angle brakes the rotor
%                      (rad/s^2 per rad).
%
%   This is a tool for designing controllers. Simulations use the complete
%   turbine model.

arguments
    turbine (1,1) struct
    windSpeed double {mustBeFinite, mustBePositive}
end

speedStep = 1e-3;  % rad/s
angleStep = 1e-3;  % rad
ratedSpeed = repmat(turbine.ratedRotorSpeed, size(windSpeed));
pitchAngle = arrayfun(@(speed) findSteadyPitchAngle(turbine, speed), windSpeed);

linear.windSpeed = windSpeed;
linear.pitchAngle = pitchAngle;
linear.selfCorrection = -(accelerationAt(ratedSpeed + speedStep, pitchAngle) - ...
    accelerationAt(ratedSpeed - speedStep, pitchAngle)) / (2 * speedStep);
linear.pitchEffect = -(accelerationAt(ratedSpeed, pitchAngle + angleStep) - ...
    accelerationAt(ratedSpeed, pitchAngle - angleStep)) / (2 * angleStep);

    function angularAcceleration = accelerationAt(rotorSpeed, angle)
        aerodynamics = calculateAerodynamics(turbine, windSpeed, rotorSpeed, angle);
        angularAcceleration = calculateRotorAcceleration(turbine, ...
            aerodynamics.torque, turbine.generatorTorque, rotorSpeed);
    end
end
