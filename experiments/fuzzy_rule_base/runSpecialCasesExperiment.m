function runSpecialCasesExperiment()
%RUNSPECIALCASESEXPERIMENT Evaluate inputs where a fuzzy system may misbehave.

% Make the project functions available when the session is not initialised.
if isempty(which("createPitchFIS"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

config = fuzzyConfig();
fis = createPitchFIS(config);

printCases("Near zero", [0 0; 0.01 0; -0.01 0; 0 0.01; 0 -0.01]);
printCases("Small errors, constant speed", [0.05 0; -0.05 0; 0.1 0; -0.1 0]);
printCases("Around the corner at 0.6", [0.59 0; 0.6 0; 0.61 0; -0.59 0; -0.6 0; -0.61 0]);
printCases("Too fast, but slowing down", [0.2 -0.2; 0.5 -0.5; 0.5 -1; 1 -1]);
printCases("Too slow, but speeding up", [-0.2 0.2; -0.5 0.5; -0.5 1; -1 1]);
printCases("Right speed, but changing", [0 1; 0 -1]);
printCases("Smallest and largest values", [-1 -1; -1 0; 1 0; 1 1]);
printCases("Same error, growing trend", [0.5 0; 0.5 0.1; 0.5 0.2; 0.5 0.3; 0.5 0.4; 0.5 0.6]);

    function printCases(titleText, inputs)
        outputs = round(evalfis(fis, inputs), 4) + 0;       % + 0 turns -0 into 0
        fprintf("\n%s\n  %8s %8s %10s %10s\n", titleText, "error", "rate", "output", "deg/s");
        fprintf("  %8.2f %8.2f %10.4f %10.2f\n", ...
            [inputs, outputs, scalePitchRateOutput(config, outputs)].');
    end
end
