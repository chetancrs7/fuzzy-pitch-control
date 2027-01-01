function printStudy(study, files)
%PRINTSTUDY Show the result of a parameter search.
%   PRINTSTUDY(STUDY, FILES) prints the original and the best parameters, their
%   scores, and how many candidates were rated. STUDY comes from searchParameters
%   and FILES from saveStudy.

arguments
    study (1,1) struct
    files (1,1) struct
end

history = study.history;
parameters = study.search.parameters;
fprintf("\n%s: %d candidates, %d simulated, %d rejected before a simulation, %d failed, %.0f min\n", ...
    study.name, height(history), nnz(history.Status == "valid"), ...
    nnz(history.Status == "rejected"), nnz(history.Status == "failed"), study.duration / 60);
fprintf("  Refinement: %s\n", study.refinementStop);
fprintf("  %-34s %-14s %10s %10s   %s\n", "Parameter", "Unit", "Original", "Best", "Search range");
original = history{1, [parameters.name]};
for index = 1:numel(parameters)
    parameter = parameters(index);
    fprintf("  %-34s %-14s %10.4g %10.4g   %.4g to %.4g\n", parameter.label, parameter.unit, ...
        original(index), study.best.values(index), parameter.lower, parameter.upper);
end
fprintf("  %-49s %10.4f %10.4f   (%+.1f %%), candidate %d\n", "Score, smaller is better", ...
    history.Score(1), study.best.score, 100 * (study.best.score / history.Score(1) - 1), study.best.index);
fprintf("  Data: %s\n", files.data);
end
