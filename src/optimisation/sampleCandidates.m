function unitValues = sampleCandidates(parameterCount, candidateCount, seed)
%SAMPLECANDIDATES Spread random candidates evenly over the search range.
%   UNITVALUES = SAMPLECANDIDATES(PARAMETERCOUNT, CANDIDATECOUNT, SEED) returns one
%   row per candidate, with values between 0 and 1. convertFromUnitRange turns
%   them into parameter values. The same seed always gives the same candidates.
%
%   The method is called Latin hypercube sampling. Each parameter range is divided
%   into as many parts as there are candidates, and every part is used exactly
%   once. Purely random numbers would leave gaps and clusters, and a grid would
%   repeat the same few values of each parameter again and again.

arguments
    parameterCount (1,1) double {mustBeInteger, mustBePositive}
    candidateCount (1,1) double {mustBeInteger, mustBeNonnegative}
    seed (1,1) double {mustBeInteger, mustBeNonnegative}
end

stream = createRandomStream("search", seed);
unitValues = zeros(candidateCount, parameterCount);
for column = 1:parameterCount
    part = randperm(stream, candidateCount).';
    unitValues(:, column) = (part - rand(stream, candidateCount, 1)) / candidateCount;
end
end
