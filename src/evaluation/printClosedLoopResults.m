function printClosedLoopResults(results, title)
%PRINTCLOSEDLOOPRESULTS Print the measured behaviour of one closed-loop run.
%   PRINTCLOSEDLOOPRESULTS(RESULTS, TITLE) prints the extreme rotor speeds, the
%   settling time, the pitch movement, the power and how often the actuator
%   reached a limit. RESULTS comes from simulateClosedLoop.

arguments
    results (1,1) struct
    title (1,1) string
end

ratedPower = getTurbineParameters().ratedElectricalPower;
speed = results.rotorSpeedRpm;
reference = results.referenceRotorSpeedRpm(1);
[highest, highestIndex] = max(speed);
[lowest, lowestIndex] = min(speed);

fprintf("\n%s\n", title);
fprintf("  Highest rotor speed:  %.3f rpm (%+.2f %%) at %.1f s\n", ...
    highest, (highest / reference - 1) * 100, results.time(highestIndex));
fprintf("  Lowest rotor speed:   %.3f rpm (%+.2f %%) at %.1f s\n", ...
    lowest, (lowest / reference - 1) * 100, results.time(lowestIndex));
fprintf("  Within 1 %% of the reference from %.1f s, final speed %.4f rpm\n", ...
    findSettlingTime(results), speed(end));
fprintf("  Pitch angle:          %.2f -> %.2f deg\n", results.pitchAngleDeg([1 end]));
fprintf("  Pitch-rate command:   %.2f to %.2f deg/s, actual %.2f to %.2f deg/s\n", ...
    min(results.pitchRateCommandDeg), max(results.pitchRateCommandDeg), ...
    min(results.pitchRateDeg), max(results.pitchRateDeg));
fprintf("  Electrical power:     %.3f to %.3f MW (rated %.1f), average %.3f MW\n", ...
    min(results.electricalPower) * 1e-6, max(results.electricalPower) * 1e-6, ...
    ratedPower * 1e-6, mean(results.electricalPower) * 1e-6);
fprintf("  Actuator limits reached: rate %d, angle %d of %d samples\n", ...
    nnz(results.isRateLimited), nnz(results.isAngleLimited), numel(results.time));
end
