function runRuleTableExperiment()
%RUNRULETABLEEXPERIMENT Evaluate all nine combinations of the input words.
%   Each combination is evaluated twice: where both words are fully true, so
%   that one rule decides alone, and where neighbouring words overlap.

% Make the project functions available when the session is not initialised.
if isempty(which("createPitchFIS"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

config = fuzzyConfig();
fis = createPitchFIS(config);
errorWords = [config.variables.speedError.membershipFunctions.name];
rateWords = [config.variables.errorRate.membershipFunctions.name];
commandWords = [config.variables.pitchRateCommand.membershipFunctions.name];

for distance = [0.8 0.4]
    if distance > 0.6
        fprintf("\nNine combinations, words fully true (one active rule)\n");
    else
        fprintf("\nNine combinations, overlapping words (up to four active rules)\n");
    end
    fprintf("  %-22s %6s %6s  %-13s %-13s %7s %8s\n", "Speed error, trend", ...
        "error", "rate", "Rule", "Strongest", "output", "deg/s");
    for row = 1:3
        for column = 1:3
            inputs = distance * [row - 2, column - 2];
            [output, ~, ~, ~, firing] = evalfis(fis, inputs);

            % The strongest command is the THEN part of the truest rule.
            [~, strongestRule] = max(firing);
            strongest = commandWords(fis.Rules(strongestRule).Consequent);
            output = round(output, 4) + 0;                  % + 0 turns -0 into 0
            fprintf("  %-22s %6.2f %6.2f  %-13s %-13s %7.4f %8.2f\n", ...
                errorWords(row) + ", " + rateWords(column), inputs, ...
                config.rules.commands(row, column), strongest, output, ...
                scalePitchRateOutput(config, output));
        end
    end
end
end
