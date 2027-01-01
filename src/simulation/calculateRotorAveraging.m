function remainingShare = calculateRotorAveraging(frequencies, meanWindSpeed, rotorRadius, settings)
%CALCULATEROTORAVERAGING Share of the turbulence that a whole rotor feels.
%   REMAININGSHARE = CALCULATEROTORAVERAGING(FREQUENCIES, MEANWINDSPEED,
%   ROTORRADIUS, SETTINGS) returns one factor between 0 and 1 for each frequency.
%   Multiplied by the spectrum at one point, it gives the spectrum of the wind
%   speed averaged over the rotor disc.
%
%   Inputs:
%     frequencies   - Column (Hz).
%     meanWindSpeed - (m/s)
%     rotorRadius   - (m)
%     settings      - Structure in the format of disturbanceConfig().turbulence,
%                     of which lengthScale and coherenceDecrement are used.
%
%   A slow fluctuation is a large eddy that reaches every part of the rotor. A
%   fast one is small, hits only a part of it, and is partly cancelled by others.
%   The coherence function of IEC 61400-1 describes how similar the wind is at
%   two points with the distance r:
%
%     C(f, r) = exp(-a * sqrt((f * r / V)^2 + (0.12 * r / L)^2))
%
%   The factor is the average of C over all pairs of points on the disc. Every
%   part of the disc counts equally, although the outer parts of real blades
%   contribute more to the torque.
%
%   Source of the coherence function: TurbSim User's Guide, NREL/TP-500-46198,
%   2009, eq. 47 and 49, p. 38.

arguments
    frequencies (:,1) double {mustBeNonnegative}
    meanWindSpeed (1,1) double {mustBePositive}
    rotorRadius (1,1) double {mustBePositive}
    settings (1,1) struct
end

% How often each distance occurs between two random points on a disc ("disk line
% picking"). The distances are given in radii, from 0 to 2.
distance = linspace(0, 2, 401);
density = 4 * distance / pi .* acos(distance / 2) - ...
    2 * distance .^ 2 / pi .* sqrt(1 - distance .^ 2 / 4);

separation = distance * rotorRadius;
coherence = exp(-settings.coherenceDecrement * hypot( ...
    frequencies * separation / meanWindSpeed, 0.12 * separation / settings.lengthScale));
remainingShare = trapz(distance, density .* coherence, 2);
end
