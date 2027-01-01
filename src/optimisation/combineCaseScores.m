function score = combineCaseScores(results)
%COMBINECASESCORES One score for all cases of a candidate.
%   SCORE = COMBINECASESCORES(RESULTS) averages the column Score of the table from
%   evaluateCandidate, first within each group and then over the groups. Two
%   turbulent winds with different seeds therefore count as much as one wind step.

arguments
    results table
end

score = averageMeasures(results, "Score");
end
