function settlingTime = findSettlingTime(results)
%FINDSETTLINGTIME Time after which the rotor stays within 1 % of the reference.
%   SETTLINGTIME = FINDSETTLINGTIME(RESULTS) returns a simulation time in
%   seconds: 0 when the speed never leaves the band, and NaN when it is still
%   outside at the end.

isOutside = abs(results.speedError) > 0.01 * results.referenceRotorSpeed;
lastOutside = find(isOutside, 1, "last");
if isempty(lastOutside)
    settlingTime = 0;
elseif lastOutside == numel(isOutside)
    settlingTime = NaN;
else
    settlingTime = results.time(lastOutside + 1);
end
end
