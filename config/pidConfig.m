function config = pidConfig()
%PIDCONFIG Design values of the PID pitch controller.
%   CONFIG = PIDCONFIG() returns the gains, limits and starting values.
%   validatePidConfiguration checks them, and createPidController builds the
%   controller.
%
%   The controller calculates a pitch rate in deg/s from the speed error in
%   rad/s. The units of the gains follow from that.
%
%   Fields:
%     gains      - proportional, integral and derivative gain.
%     gainStatus - "initial", "tuned" or "validated". It describes how far the
%                  gains can be trusted and does not change the calculation.
%     derivativeFilterTime - Response time of the derivative filter (s).
%     outputLimitDeg       - Largest pitch-rate command (deg/s).
%     integralLimitDeg     - Largest contribution of the integral (deg/s).
%     hasAntiWindup        - Stop the integral while the output is at its limit.
%     sampleTime           - Time step that belongs to initial.speedError (s).
%     initial              - Integral contribution (deg/s) and previous speed
%                            error (rad/s) before the first update.

% --- Gains ---
% docs/controller_design/pid_tuning.md explains how they were found.
config.gains.proportional = 34;     % deg/s per rad/s
config.gains.integral = 1.8;        % deg/s per rad
config.gains.derivative = 67;       % deg/s per rad/s^2
config.gainStatus = "tuned";

% --- Derivative filter ---
config.derivativeFilterTime = 0.1;  % s, zero switches the filter off

% --- Limits ---
% The fastest movement of the actuator. Both use the same value, so the
% controller knows when a larger command would have no effect.
config.outputLimitDeg = actuatorConfig().reference.maxPitchRateDeg; % deg/s
% The integral only has to supply the pitch rate for steadily changing wind. It
% needed less than 0.8 deg/s in the fastest ramps of runAntiWindupCheck.
config.integralLimitDeg = 1;        % deg/s
config.hasAntiWindup = true;

% --- Start ---
% NaN means that there is no earlier measurement. The first derivative is then
% zero. The time of the first update is unknown to the controller, so an
% earlier error, if there is one, is taken to be one sample time old.
config.sampleTime = actuatorConfig().simulation.sampleTime; % s
config.initial.integralDeg = 0;     % deg/s
config.initial.speedError = NaN;    % rad/s
end
