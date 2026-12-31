function state = createFuzzyControllerState()
%CREATEFUZZYCONTROLLERSTATE Memory of the fuzzy controller before it starts.
%   STATE = CREATEFUZZYCONTROLLERSTATE() returns a structure in which
%   updateFuzzyController stores its latest values:
%     time                 - Time of the latest update (s).
%     speedError           - Rotor speed minus reference (rad/s).
%     speedErrorRate       - Rate of change of the error (rad/s^2).
%     speedErrorNorm       - Speed error as the fuzzy system sees it (-).
%     errorRateNorm        - Error rate as the fuzzy system sees it (-).
%     pitchRateCommandNorm - Output of the fuzzy system (-).
%     pitchRateCommandDeg  - Command for the pitch actuator (deg/s).
%
%   Only time and speedError influence the next update. The other values are
%   kept so that a simulation can record them. NaN means "no update yet".

state = struct("time", NaN, "speedError", NaN, "speedErrorRate", NaN, ...
    "speedErrorNorm", NaN, "errorRateNorm", NaN, ...
    "pitchRateCommandNorm", NaN, "pitchRateCommandDeg", NaN);
end
