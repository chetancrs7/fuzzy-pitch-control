function values = convertFromUnitRange(parameters, unitValues)
%CONVERTFROMUNITRANGE Turn positions between the bounds into parameter values.
%   VALUES = CONVERTFROMUNITRANGE(PARAMETERS, UNITVALUES) is the reverse of
%   convertToUnitRange. The result never leaves the bounds, not even by a rounding
%   error.

arguments
    parameters (1,:) struct
    unitValues (:,:) double {mustBeBetween(unitValues, 0, 1)}
end

values = zeros(size(unitValues));
for index = 1:numel(parameters)
    lower = parameters(index).lower;
    upper = parameters(index).upper;
    if parameters(index).isLogarithmic
        column = lower * (upper / lower) .^ unitValues(:, index);
    else
        column = lower + (upper - lower) * unitValues(:, index);
    end
    values(:, index) = min(max(column, lower), upper);
end
end
