function [isAccepted, reason] = checkCandidate(controllerType, config, limits)
%CHECKCANDIDATE Reject unusable controller settings before any simulation.
%   [ISACCEPTED, REASON] = CHECKCANDIDATE(CONTROLLERTYPE, CONFIG, LIMITS) examines
%   a structure in the format of pidConfig or fuzzyConfig. LIMITS is the field of
%   the same name in optimisationConfig. REASON is empty for an accepted candidate
%   and explains the rejection otherwise.
%
%   PID: validatePidConfiguration accepts the values, and swings die out quickly
%   enough at every wind speed, calculated by calculateLoopDamping.
%   Fuzzy: validateFuzzyConfiguration accepts the values, and neighbouring
%   membership functions overlap neither too little nor too much.
%
%   The check takes milliseconds, and a simulation of all cases takes seconds.

arguments
    controllerType (1,1) string {mustBeMember(controllerType, ["pid", "fuzzy"])}
    config (1,1) struct
    limits (1,1) struct
end

reason = "";
try
    if controllerType == "pid"
        validatePidConfiguration(config);
    else
        validateFuzzyConfiguration(config);
    end
catch problem
    if ~startsWith(problem.identifier, "fuzzyPitch:validate")
        rethrow(problem); % a programming error, not a bad candidate
    end
    reason = string(problem.message);
end

if reason == "" && controllerType == "pid"
    reason = checkDamping(config, limits);
elseif reason == ""
    reason = checkOverlap(config.variables, limits.overlapRange);
end
isAccepted = reason == "";
end

function reason = checkDamping(config, limits)
%CHECKDAMPING Compare the worst damping ratio with the required one.
reason = "";
linear = linearizeTurbine(getTurbineParameters(), limits.dampingWindSpeeds);
damping = calculateLoopDamping(linear, config, getPitchActuatorParameters());
[lowest, index] = min(damping);
if ~(lowest >= limits.minDampingRatio)
    reason = compose("The damping ratio is %.2f at %g m/s, and at least %.2f is required.", ...
        lowest, limits.dampingWindSpeeds(index), limits.minDampingRatio);
end
end

function reason = checkOverlap(variables, overlapRange)
%CHECKOVERLAP Examine every pair of neighbouring membership functions.
reason = "";
for name = string(fieldnames(variables)).'
    overlap = calculateMembershipOverlap(variables.(name));
    isUnusable = overlap < overlapRange(1) | overlap > overlapRange(2);
    if any(isUnusable)
        pair = find(isUnusable, 1);
        functions = variables.(name).membershipFunctions;
        reason = compose("%s: %s and %s cross at %.2f, but %.2f to %.2f is required.", ...
            name, functions(pair).name, functions(pair + 1).name, overlap(pair), overlapRange);
        return
    end
end
end
