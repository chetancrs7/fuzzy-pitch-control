function validateResults(results)
%VALIDATERESULTS Stop when the recorded signals do not fit together.
%   VALIDATERESULTS(RESULTS) checks the results of simulateClosedLoop: every
%   signal of describeSignals exists, has one value for each time and is finite,
%   and the time increases from zero. A simulation that stopped early passes,
%   because the signals up to that moment are valid.

arguments
    results (1,1) struct
end

signals = describeSignals(results.controllerName);
for name = signals.Name.'
    path = cellstr(split(name, "."));
    try
        values = getfield(results, path{:});
    catch
        error("fuzzyPitch:validateResults:missingSignal", ...
            "The results contain no signal called %s.", name);
    end
    if ~iscolumn(values) || numel(values) ~= numel(results.time)
        error("fuzzyPitch:validateResults:sizeMismatch", ...
            "The signal %s must be a column with one value for each of the %d times.", ...
            name, numel(results.time));
    end
    if ~all(isfinite(values))
        error("fuzzyPitch:validateResults:nonFiniteValue", ...
            "The signal %s contains NaN or Inf, first at %.4f s.", ...
            name, results.time(find(~isfinite(values), 1)));
    end
end
if results.time(1) ~= 0 || any(diff(results.time) <= 0)
    error("fuzzyPitch:validateResults:invalidTime", ...
        "The time must start at zero and increase from one row to the next.");
end
end
