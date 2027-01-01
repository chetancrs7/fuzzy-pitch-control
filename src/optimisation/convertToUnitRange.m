function unitValues = convertToUnitRange(parameters, values)
%CONVERTTOUNITRANGE Express parameter values as positions between their bounds.
%   UNITVALUES = CONVERTTOUNITRANGE(PARAMETERS, VALUES) returns 0 for the lower
%   and 1 for the upper bound. VALUES has one column per parameter and any number
%   of rows. The search works with these numbers, so that a gain of 100 and a
%   filter time of 0.1 s are treated alike.
%
%   A logarithmic parameter moves in factors: from 1 to 100, the middle is 10.
%   convertFromUnitRange is the reverse.

arguments
    parameters (1,:) struct
    values (:,:) double
end

unitValues = zeros(size(values));
for index = 1:numel(parameters)
    bounds = [parameters(index).lower, parameters(index).upper];
    column = values(:, index);
    if parameters(index).isLogarithmic
        bounds = log(bounds);
        column = log(column);
    end
    unitValues(:, index) = (column - bounds(1)) / (bounds(2) - bounds(1));
end
end
