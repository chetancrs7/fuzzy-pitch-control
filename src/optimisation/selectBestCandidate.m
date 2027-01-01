function index = selectBestCandidate(history)
%SELECTBESTCANDIDATE Row of the valid candidate with the lowest score.
%   INDEX = SELECTBESTCANDIDATE(HISTORY) examines the table of searchParameters.
%   The first one wins when several have the same score. The original parameters
%   are in the first row, so they are replaced only by something better.

arguments
    history table
end

scores = history.Score;
scores(history.Status ~= "valid" | ~isfinite(scores)) = Inf;
[lowest, index] = min(scores);
if isempty(lowest) || ~isfinite(lowest)
    error("fuzzyPitch:selectBestCandidate:noValidCandidate", ...
        "None of the %d candidates could be simulated in every case.", height(history));
end
end
