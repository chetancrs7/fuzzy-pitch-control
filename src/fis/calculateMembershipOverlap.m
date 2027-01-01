function overlap = calculateMembershipOverlap(variable)
%CALCULATEMEMBERSHIPOVERLAP How much neighbouring membership functions overlap.
%   OVERLAP = CALCULATEMEMBERSHIPOVERLAP(VARIABLE) takes one variable of
%   fuzzyConfig, such as config.variables.speedError, and returns one number for
%   each pair of neighbours: the degree to which both are true where they cross.
%
%     0    - they only touch, so a value there belongs to no word
%     0.5  - one fades out as fast as the other fades in
%     1    - both are completely true at the same place
%
%   The functions must be triangles or trapezoids, listed from left to right.
%   validateFuzzyConfiguration checks this.

arguments
    variable (1,1) struct
end

functions = variable.membershipFunctions;
overlap = zeros(1, numel(functions) - 1);
for index = 1:numel(overlap)
    left = functions(index).parameters;
    right = functions(index + 1).parameters;
    % The left one falls from 1 to 0, and the right one rises from 0 to 1.
    fallingWidth = left(end) - left(end - 1);
    risingWidth = right(2) - right(1);
    height = (left(end) - right(1)) / (fallingWidth + risingWidth);
    overlap(index) = min(max(height, 0), 1);
end
end
