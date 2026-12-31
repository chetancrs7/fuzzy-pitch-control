function runPitchDirectionCheck()
%RUNPITCHDIRECTIONCHECK Check that more pitch lowers the power.
%   The meaning of the fuzzy output depends on this. The check covers 12 to
%   25 m/s, rotor speeds from 90 to 110 % of rated speed, and every pitch
%   angle in the power coefficient table.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

turbine = getTurbineParameters();
step = 0.25;                                                % deg
pitchAngleDeg = 0:step:30;
rotorSpeeds = turbine.ratedRotorSpeed * (0.90:0.05:1.10);   % rad/s
[pitchGrid, speedGrid] = ndgrid(deg2rad(pitchAngleDeg), rotorSpeeds);

fprintf("\nDoes more pitch lower the power?\n");
fprintf("  %-8s %14s %20s %28s\n", "Wind", "Steady angle", "Effect there", "Reversed below");
smallestMargin = Inf;
for windSpeed = 12:25
    steadyAngleDeg = rad2deg(findSteadyPitchAngle(turbine, windSpeed));
    power = calculateAerodynamics(turbine, repmat(windSpeed, size(pitchGrid)), ...
        speedGrid, pitchGrid).power;

    nearSteady = calculateAerodynamics(turbine, [windSpeed windSpeed], ...
        turbine.ratedRotorSpeed * [1 1], deg2rad(steadyAngleDeg + [0 step])).power;
    effect = diff(nearSteady) / step / 1000;                % kW per degree

    % The last angle at which one more step still raises the power, for the
    % least favourable rotor speed.
    lastReversed = find(any(diff(power, 1, 1) >= 0, 2), 1, "last");
    if isempty(lastReversed)
        reversal = "never";
    else
        reversalAngleDeg = pitchAngleDeg(lastReversed + 1);
        smallestMargin = min(smallestMargin, steadyAngleDeg - reversalAngleDeg);
        reversal = compose("%.2f deg", reversalAngleDeg);
    end
    fprintf("  %-8s %10.2f deg %13.0f kW/deg %28s\n", compose("%d m/s", windSpeed), ...
        steadyAngleDeg, effect, reversal);
end
fprintf("  The reversal is always at least %.1f deg below the steady angle.\n", smallestMargin);
end
