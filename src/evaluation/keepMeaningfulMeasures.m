function metrics = keepMeaningfulMeasures(metrics, response)
%KEEPMEANINGFULMEASURES Remove reaction times that have no meaning in a situation.
%   METRICS = KEEPMEANINGFULMEASURES(METRICS, RESPONSE) takes the structure from
%   calculatePerformanceMetrics and replaces measures with NaN when their
%   definition does not fit the disturbance. RESPONSE says what the disturbance is:
%
%     "start_error" - Nothing changes, but the rotor starts at a wrong speed.
%                     Kept: rise time, overshoot, undershoot and settling time. The
%                     largest error is the start value, so the peak time says nothing.
%     "step"        - The wind changes at once. Kept: overshoot, undershoot, peak
%                     time and settling time. Recovery time is the same number here.
%                     There is no rise time, because the reference does not change.
%     "ramp"        - The wind changes for a while. Kept: overshoot, undershoot, peak
%                     time and recovery time, which counts from the end of the change.
%                     A settling time would mainly contain the length of the change.
%     "continuous"  - The disturbance never ends, such as turbulence, noise or a
%                     wrong sensor. Nothing is kept, because the rotor cannot settle.
%                     The largest error describes the extremes instead.
%
%   Settling and recovery time are also NaN when the rotor has not settled at the
%   end. hasSettled then tells the difference.

arguments
    metrics (1,1) struct
    response (1,1) string {mustBeMember(response, ["start_error", "step", "ramp", "continuous"])}
end

reactions = ["overshoot", "undershoot", "riseTime", "peakTime", "settlingTime", "recoveryTime"];
kept.start_error = ["overshoot", "undershoot", "riseTime", "settlingTime"];
kept.step = ["overshoot", "undershoot", "peakTime", "settlingTime", "recoveryTime"];
kept.ramp = ["overshoot", "undershoot", "peakTime", "recoveryTime"];
kept.continuous = strings(1, 0);

for name = setdiff(reactions, kept.(response))
    metrics.(name) = NaN;
end
if ~metrics.hasSettled
    metrics.settlingTime = NaN;
    metrics.recoveryTime = NaN;
end
end
