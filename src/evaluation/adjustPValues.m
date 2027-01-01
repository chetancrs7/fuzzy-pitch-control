function adjusted = adjustPValues(pValues)
%ADJUSTPVALUES Correct p-values for the number of tests (Holm's method).
%   ADJUSTED = ADJUSTPVALUES(PVALUES) returns an array of the same size. Compare it
%   with the significance level instead of the original values.
%
%   Whoever performs 20 tests at a level of 5 % must expect one false alarm. Holm's
%   method keeps the chance of any false alarm among all tests below the level. It
%   multiplies the smallest value with the number of tests, the second smallest with
%   one less, and so on. An adjusted value is never below the one before it.

arguments
    pValues double {mustBeBetween(pValues, 0, 1)}
end

[sorted, order] = sort(pValues(:));
remaining = (numel(sorted):-1:1).';
adjusted = zeros(size(pValues));
adjusted(order) = min(1, cummax(sorted .* remaining));
end
