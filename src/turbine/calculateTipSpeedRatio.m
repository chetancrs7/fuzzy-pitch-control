function tipSpeedRatio = calculateTipSpeedRatio(rotorSpeed, windSpeed, rotorRadius)
%CALCULATETIPSPEEDRATIO Blade tip speed divided by wind speed.
%   TIPSPEEDRATIO = CALCULATETIPSPEEDRATIO(ROTORSPEED, WINDSPEED, ROTORRADIUS)
%   returns omega*R/v, which has no unit.
%
%   Inputs:
%     rotorSpeed  - Low-speed shaft angular velocity (rad/s), zero or more.
%     windSpeed   - Wind speed (m/s), more than zero.
%     rotorRadius - Rotor radius (m).
%
%   ROTORSPEED and WINDSPEED can be arrays of the same size.

arguments
    rotorSpeed double {mustBeFinite, mustBeNonnegative}
    windSpeed double {mustBeFinite, mustBePositive}
    rotorRadius (1,1) double {mustBeFinite, mustBePositive}
end

tipSpeedRatio = rotorSpeed .* rotorRadius ./ windSpeed;
end
