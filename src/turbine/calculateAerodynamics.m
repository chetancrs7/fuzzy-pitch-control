function aerodynamics = calculateAerodynamics(turbine, windSpeed, rotorSpeed, pitchAngle)
%CALCULATEAERODYNAMICS Power and torque that the wind gives to the rotor.
%   AERODYNAMICS = CALCULATEAERODYNAMICS(TURBINE, WINDSPEED, ROTORSPEED,
%   PITCHANGLE) evaluates the steady aerodynamic relationships
%
%     P = 1/2 * rho * A * Cp(lambda, beta) * v^3
%     T = P / omega
%
%   Inputs:
%     turbine    - Structure from getTurbineParameters.
%     windSpeed  - Wind speed averaged over the rotor (m/s), more than zero.
%     rotorSpeed - Low-speed shaft angular velocity (rad/s), zero or more.
%     pitchAngle - Blade pitch angle (rad).
%   The last three inputs can be scalars or arrays of the same size.
%
%   AERODYNAMICS has these fields:
%     tipSpeedRatio    - lambda (-).
%     powerCoefficient - Cp (-).
%     power            - Aerodynamic power (W).
%     torque           - Aerodynamic torque on the low-speed shaft (N*m).
%     isWithinTable    - False where lambda is outside the table, so that the
%                        other values are only safe placeholders.

arguments
    turbine (1,1) struct
    windSpeed double {mustBeFinite, mustBePositive}
    rotorSpeed double {mustBeFinite, mustBeNonnegative}
    pitchAngle double {mustBeFinite}
end

tipSpeedRatio = calculateTipSpeedRatio(rotorSpeed, windSpeed, turbine.rotorRadius);
[powerCoefficient, torqueCoefficient, isWithinTable] = ...
    evaluatePowerCoefficient(turbine.rotorPerformance, tipSpeedRatio, pitchAngle);

availablePower = 0.5 * turbine.airDensity * turbine.sweptArea .* windSpeed.^3;

aerodynamics.tipSpeedRatio = tipSpeedRatio;
aerodynamics.powerCoefficient = powerCoefficient;
aerodynamics.power = availablePower .* powerCoefficient;

% P/omega equals (availablePower * R / v) * Cp/lambda. This form gives the
% same torque without dividing by a rotor speed that may be zero.
aerodynamics.torque = availablePower .* turbine.rotorRadius ./ windSpeed .* torqueCoefficient;
aerodynamics.isWithinTable = isWithinTable;
end
