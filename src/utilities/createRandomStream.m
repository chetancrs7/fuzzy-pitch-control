function stream = createRandomStream(source, seed)
%CREATERANDOMSTREAM Repeatable random numbers for one source of disturbance.
%   STREAM = CREATERANDOMSTREAM(SOURCE, SEED) returns a new RandStream at its
%   beginning. The same source and seed always give the same numbers. SOURCE is
%   "turbulence", "noise" or "search", which draws candidates for the controller
%   tuning. Different sources are independent of each other, even when they use the
%   same seed.
%
%   The stream is separate from the generator behind rand and randn. Neither
%   reads or changes the other.
%
%   Example:
%     errors = randn(createRandomStream("noise", 1), 100, 1);

arguments
    source (1,1) string {mustBeMember(source, ["turbulence", "noise", "search"])}
    seed (1,1) double {mustBeInteger, mustBeNonnegative, mustBeLessThan(seed, 4294967296)}
end

% Add new sources at the end. Another order would change every stored result.
sources = ["turbulence", "noise", "search"];
stream = RandStream.create("Threefry", "Seed", seed, ...
    "NumStreams", 8, "StreamIndices", find(sources == source));
end
