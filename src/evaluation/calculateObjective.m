function [score, parts] = calculateObjective(metrics, objective, hasSettlingTime)
%CALCULATEOBJECTIVE Turn the measures of one simulation into one score.
%   SCORE = CALCULATEOBJECTIVE(METRICS, OBJECTIVE) returns a number that is zero
%   for a perfect simulation. Smaller is better:
%
%     score = sum(weight * measure / scale) / sum(weight)
%
%   Dividing by the scale removes the unit. A part of 1 therefore means "as large
%   as is ordinary for this turbine", and only the weights decide how much it
%   matters.
%   SCORE = CALCULATEOBJECTIVE(METRICS, OBJECTIVE, HASSETTLINGTIME) leaves the
%   settling time out when HASSETTLINGTIME is false, because a rotor cannot settle
%   while the disturbance continues. The other weights then share its weight.
%   [SCORE, PARTS] = ... also returns each measure divided by its scale, before
%   the weight. A part that was left out is NaN.
%
%   Inputs:
%     metrics   - Structure from calculatePerformanceMetrics.
%     objective - Field of the same name in optimisationConfig.
%
%   The parts use these measures:
%     speed         - speedRmse
%     overshoot     - overshoot
%     settling      - settlingTime
%     power         - powerFluctuation. With a constant generator torque, power
%                     follows the speed, and powerRmse would count the same error
%                     a second time.
%     pitchActivity - pitchTravelRate
%     limits        - limitRequestShare + angleLimitShare

arguments
    metrics (1,1) struct
    objective (1,1) struct
    hasSettlingTime (1,1) logical = true
end

checkObjective(objective);
measures.speed = metrics.speedRmse;
measures.overshoot = metrics.overshoot;
measures.settling = metrics.settlingTime;
measures.power = metrics.powerFluctuation;
measures.pitchActivity = metrics.pitchTravelRate;
measures.limits = metrics.limitRequestShare + metrics.angleLimitShare;
if any(structfun(@isnan, measures))
    error("fuzzyPitch:calculateObjective:undefinedMeasure", ...
        "A measure is NaN, so the simulation cannot be rated.");
end
if ~hasSettlingTime
    measures.settling = NaN; % marks the part that is left out
end

weightedSum = 0;
weightSum = 0;
for name = string(fieldnames(measures)).'
    parts.(name) = measures.(name) / objective.scales.(name);
    if ~isnan(parts.(name))
        weightedSum = weightedSum + objective.weights.(name) * parts.(name);
        weightSum = weightSum + objective.weights.(name);
    end
end
score = weightedSum / weightSum;
end

function checkObjective(objective)
%CHECKOBJECTIVE Stop when a weight or a scale is missing or has no meaning.
names = ["speed", "overshoot", "settling", "power", "pitchActivity", "limits"];
for name = names
    if ~isfield(objective.scales, name) || ~isfield(objective.weights, name)
        error("fuzzyPitch:calculateObjective:missingValue", ...
            "The objective needs a scale and a weight for ""%s"".", name);
    end
    scale = objective.scales.(name);
    weight = objective.weights.(name);
    if ~(isscalar(scale) && isfinite(scale) && scale > 0 && ...
            isscalar(weight) && isfinite(weight) && weight >= 0)
        error("fuzzyPitch:calculateObjective:invalidValue", ...
            "The scale of ""%s"" must be above zero, and its weight must not be negative.", name);
    end
end
weights = objective.weights;
if weights.speed + weights.overshoot + weights.power + weights.pitchActivity + weights.limits <= 0
    error("fuzzyPitch:calculateObjective:noWeight", ...
        "At least one weight besides the settling time must be above zero.");
end
end
