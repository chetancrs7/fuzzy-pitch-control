function state = createPidControllerState(config)
%CREATEPIDCONTROLLERSTATE Memory of the PID controller before it starts.
%   STATE = CREATEPIDCONTROLLERSTATE(CONFIG) returns a structure in which
%   updatePidController stores its latest values. Using a new structure
%   instead of the old one resets the controller.
%
%     time                - Time of the latest update (s).
%     speedError          - Rotor speed minus reference (rad/s).
%     speedErrorRate      - Rate of change of the error, unfiltered (rad/s^2).
%     filteredErrorRate   - The same after the derivative filter (rad/s^2).
%     proportionalDeg     - Contribution of the proportional part (deg/s).
%     integralDeg         - Contribution of the integral part (deg/s).
%     derivativeDeg       - Contribution of the derivative part (deg/s).
%     unlimitedCommandDeg - Sum of the three contributions (deg/s).
%     pitchRateCommandDeg - The sum after the output limit (deg/s).
%     isOutputLimited     - True when the output limit changed the command.
%     isIntegralHeld      - True when the anti-windup logic stopped the integral.
%
%   Only time, speedError, filteredErrorRate and integralDeg influence the next
%   update. The other values are kept so that a simulation can record them.
%   NaN means "no update yet".

arguments
    config (1,1) struct = pidConfig()
end

state = struct("time", NaN, "speedError", config.initial.speedError, ...
    "speedErrorRate", NaN, "filteredErrorRate", 0, ...
    "proportionalDeg", NaN, "integralDeg", config.initial.integralDeg, "derivativeDeg", NaN, ...
    "unlimitedCommandDeg", NaN, "pitchRateCommandDeg", NaN, ...
    "isOutputLimited", false, "isIntegralHeld", false);
end
