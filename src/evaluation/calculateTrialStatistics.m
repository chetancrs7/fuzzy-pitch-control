function statistics = calculateTrialStatistics(values, confidenceLevel)
%CALCULATETRIALSTATISTICS Describe the results of repeated random simulations.
%   STATISTICS = CALCULATETRIALSTATISTICS(VALUES, CONFIDENCELEVEL) returns the fields
%     count, mean, standardDeviation, median, minimum, maximum
%     lowerBound, upperBound - Confidence interval of the mean.
%
%   The interval is mean +/- t * standardDeviation / sqrt(count). With a level of
%   0.95, intervals made in this way contain the true mean in 95 of 100 studies.
%   The true mean is the one of infinitely many seeds. The factor t follows from
%   Student's t distribution, which assumes that the means of repeated studies are
%   normally distributed. This is a good approximation for about 20 values without
%   extreme outliers. A single value has no spread, so its bounds are NaN.
%
%   VALUES must not contain NaN. Whoever leaves out a failed simulation must say so.

arguments
    values (:,1) double {mustBeNonempty, mustBeFinite}
    confidenceLevel (1,1) double {mustBeGreaterThan(confidenceLevel, 0), ...
        mustBeLessThan(confidenceLevel, 1)} = 0.95
end

count = numel(values);
statistics.count = count;
statistics.mean = mean(values);
statistics.standardDeviation = std(values);
statistics.median = median(values);
statistics.minimum = min(values);
statistics.maximum = max(values);
halfWidth = NaN;
if count > 1
    % The t distribution written with the incomplete beta function, which is part
    % of MATLAB. The function tinv would need another toolbox.
    freedom = count - 1;
    share = betaincinv(1 - confidenceLevel, freedom / 2, 0.5);
    factor = sqrt(freedom * (1 / share - 1));
    halfWidth = factor * statistics.standardDeviation / sqrt(count);
else
    statistics.standardDeviation = NaN;
end
statistics.lowerBound = statistics.mean - halfWidth;
statistics.upperBound = statistics.mean + halfWidth;
end
