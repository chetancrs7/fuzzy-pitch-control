function gains = calculatePidGains(linear, naturalFrequency, dampingRatio, recoveryRate)
%CALCULATEPIDGAINS PID gains that give the rotor a chosen way of settling.
%   GAINS = CALCULATEPIDGAINS(LINEAR, NATURALFREQUENCY, DAMPINGRATIO,
%   RECOVERYRATE) returns the fields proportional, integral and derivative in
%   the units of pidConfig.
%
%   Inputs:
%     linear           - Structure from linearizeTurbine, for one wind speed.
%     naturalFrequency - How fast the speed error should react (rad/s).
%     dampingRatio     - 0 swings forever, 1 settles without swinging.
%     recoveryRate     - How fast the integral removes what is left (1/s). Zero
%                        gives a controller without an integral.
%
%   The actuator adds the pitch rate up to an angle. Without its lag, the speed
%   error e in the closed loop follows
%
%     e''' + (a + b*Kd) e'' + b*Kp e' + b*Ki e = 0
%
%   where a is selfCorrection and b is pitchEffect. The gains are chosen so that
%   this equation has the same solutions as
%
%     (s + recoveryRate) * (s^2 + 2*dampingRatio*naturalFrequency*s
%                               + naturalFrequency^2) = 0
%
%   The result is a starting point. It is exact only at one wind speed and
%   ignores the actuator lag, the derivative filter and the sampling, which
%   calculateLoopDamping includes.

arguments
    linear (1,1) struct
    naturalFrequency (1,1) double {mustBeFinite, mustBePositive}
    dampingRatio (1,1) double {mustBeFinite, mustBePositive}
    recoveryRate (1,1) double {mustBeFinite, mustBeNonnegative}
end

swing = 2 * dampingRatio * naturalFrequency;
derivative = (recoveryRate + swing - linear.selfCorrection) / linear.pitchEffect;
if derivative < 0
    error("fuzzyPitch:calculatePidGains:targetTooSlow", ...
        "The rotor settles faster than requested without a controller. " + ...
        "Choose a higher natural frequency or damping ratio.");
end

% The result for a pitch rate in rad/s has to be converted to deg/s.
gains.proportional = rad2deg((naturalFrequency^2 + swing * recoveryRate) / linear.pitchEffect);
gains.integral = rad2deg(recoveryRate * naturalFrequency^2 / linear.pitchEffect);
gains.derivative = rad2deg(derivative);
end
