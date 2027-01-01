function count = countPitchReversals(pitchAngleDeg, tolerance)
%COUNTPITCHREVERSALS How often the blades change their direction.
%   COUNT = COUNTPITCHREVERSALS(PITCHANGLEDEG, TOLERANCE) follows the pitch angle
%   (deg) and counts every change between turning up and turning down. A movement
%   counts only when it is larger than TOLERANCE (deg), measured from the last
%   turning point. Smaller trembling, such as rounding errors, is ignored.
%
%   Example: up by 2 deg, down by 0.05 deg and further up is no reversal with a
%   tolerance of 0.1 deg.
%     countPitchReversals([0 2 1.95 4], 0.1)   % 0
%     countPitchReversals([0 2 1 4], 0.1)      % 2

arguments
    pitchAngleDeg (:,1) double {mustBeFinite}
    tolerance (1,1) double {mustBeFinite, mustBeNonnegative}
end

count = 0;
direction = 0;                       % unknown until the first real movement
lowest = pitchAngleDeg(1);
highest = pitchAngleDeg(1);
for angle = pitchAngleDeg.'
    lowest = min(lowest, angle);
    highest = max(highest, angle);
    if direction >= 0 && highest - angle > tolerance
        newDirection = -1;
    elseif direction <= 0 && angle - lowest > tolerance
        newDirection = 1;
    else
        continue
    end
    count = count + (direction ~= 0);
    direction = newDirection;
    lowest = angle;                  % the search for the next turning point starts here
    highest = angle;
end
end
