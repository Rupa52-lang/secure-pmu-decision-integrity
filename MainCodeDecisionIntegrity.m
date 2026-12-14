%% =====================================================================
%  SECURE DECISION-INTEGRITY FOR SMART-GRID PMU DATA
%  MAIN SCRIPT  -  STEPS 1-33 v14 (Part 1: 1-15, Part 2: 16-23, Part 3: 24-33)
%  Method: physics + robust statistics | NO AI / ML / DL
%
%  Folder plan (fixes the Step-4 / Step-8 overwrite problem):
%    Step4_SignalsOnly : Step-4 output (selected signals only)
%                        -> used by Steps 5, 6, 7
%    Step4_Cleaned     : Step-8 output (ALL columns, NaN preserved)
%                        -> used by Step 9 onward (all later steps)
%
%  Each section can also be run alone with "Run Section" (Ctrl+Enter).
%  Changes vs. original are marked with  % [FIX]  or  % [ADDED];
%  Part 3 changes with  % [v5] ... % [v12].
%  Local functions are at the VERY END of the file (MATLAB R2016b+).
%
%  Run the whole file with F5. Part 3 (Steps 24-33) can also be run
%  alone later: select from its header to the end and press F9.
%  Steps 1-23 are unchanged from v7; only Part 3 and the local
%  functions changed in v8-v12 (see the Part-3 header).
% =====================================================================

clc;
close all;
set(groot, 'defaultFigureVisible', 'off');   % [FIX] no on-screen figures (avoids graphics timeout)

%% STEP 1: Load PMU Dataset and Check Signals

dataFolder = ...
    'D:\MATLAB CODE\PMU Dataset';

% Find all PMU CSV files
files = dir(fullfile(dataFolder, 'sigId-*-PMU.csv'));

if isempty(files)
    error('No PMU CSV files found. Check the dataset folder path.');
end

fprintf('Total CSV files found: %d\n', numel(files));

% Sort files by filename
[~, order] = sort({files.name});
files = files(order);

%% Read first file and display column names

filePath = fullfile(dataFolder, files(1).name);

T = readtable(filePath, 'VariableNamingRule', 'preserve');

fprintf('\nFirst file: %s\n', files(1).name);
fprintf('Number of rows: %d\n', height(T));
fprintf('Number of columns: %d\n', width(T));

disp(' ');
disp('All available column names:');
disp(T.Properties.VariableNames');

%% Identify required signals
% [FIX] Columns are named like 'BESS.f', 'BESS.va_m' (dot, not underscore).
%       The old patterns '_f', '_v', '_i' did not match this convention.

names = string(T.Properties.VariableNames);
lowerNames = lower(names);

% Frequency signals
freqIdx = endsWith(lowerNames, ".f");

% Voltage magnitude signals
voltIdx = endsWith(lowerNames, [".va_m", ".vb_m", ".vc_m"]);

% Current magnitude signals
currIdx = endsWith(lowerNames, [".ia_m", ".ib_m", ".ic_m"]);

% Possible power signals
powerIdx = contains(lowerNames, "power") | ...
           endsWith(lowerNames, ".mw") | ...
           endsWith(lowerNames, ".p");

fprintf('\n--- FREQUENCY SIGNALS ---\n');
disp(names(freqIdx)');

fprintf('\n--- VOLTAGE MAGNITUDE SIGNALS ---\n');
disp(names(voltIdx)');

fprintf('\n--- CURRENT MAGNITUDE SIGNALS ---\n');
disp(names(currIdx)');

fprintf('\n--- POSSIBLE POWER SIGNALS ---\n');
disp(names(powerIdx)');

%% Check numeric ranges of identified signals

selectedIdx = freqIdx | voltIdx | currIdx | powerIdx;

fprintf('\n--- SIGNAL VALUE RANGES ---\n');

for k = find(selectedIdx)
    colName = T.Properties.VariableNames{k};
    x = T.(colName);

    if isnumeric(x)
        x = double(x);
        x = x(isfinite(x));

        if ~isempty(x)
            fprintf('%s: Min = %.6g, Max = %.6g, Mean = %.6g\n', ...
                colName, min(x), max(x), mean(x));
        else
            fprintf('%s: no finite values\n', colName);
        end
    else
        fprintf('%s: Non-numeric column; inspect separately.\n', ...
            colName);
    end
end

%% Check whether files have the same columns

fprintf('\n--- CHECK ALL FILES ---\n');

referenceNames = T.Properties.VariableNames;

for i = 1:numel(files)
    currentPath = fullfile(dataFolder, files(i).name);
    Ti = readtable(currentPath, ...
        'VariableNamingRule', 'preserve');

    sameColumns = isequal( ...
        referenceNames, Ti.Properties.VariableNames);

    fprintf('%s | Rows = %d | Same columns = %d\n', ...
        files(i).name, height(Ti), sameColumns);
end

fprintf('\nSTEP 1 CHECK COMPLETED.\n');


%% STEP 2: Identify Signals and Check Raw Value Ranges

names = string(T.Properties.VariableNames);
lowerNames = lower(names);

% Frequency: BESS.f, Hydro2Unit1.f, etc.
freqIdx = endsWith(lowerNames, ".f");

% Voltage magnitudes: *.va_m, *.vb_m, *.vc_m
voltIdx = endsWith(lowerNames, [".va_m", ".vb_m", ".vc_m"]);

% Current magnitudes: *.ia_m, *.ib_m, *.ic_m
currIdx = endsWith(lowerNames, [".ia_m", ".ib_m", ".ic_m"]);

% Voltage phase angles
voltAngleIdx = endsWith(lowerNames, ...
    [".va_a", ".vb_a", ".vc_a"]);

% Current phase angles
currAngleIdx = endsWith(lowerNames, ...
    [".ia_a", ".ib_a", ".ic_a"]);

% Possible direct active-power signals
powerIdx = contains(lowerNames, "power") | ...
           endsWith(lowerNames, ".mw") | ...
           endsWith(lowerNames, ".p");

fprintf('\nFREQUENCY SIGNALS:\n');
disp(names(freqIdx)');

fprintf('\nVOLTAGE MAGNITUDE SIGNALS:\n');
disp(names(voltIdx)');

fprintf('\nCURRENT MAGNITUDE SIGNALS:\n');
disp(names(currIdx)');

fprintf('\nVOLTAGE PHASE ANGLE SIGNALS:\n');
disp(names(voltAngleIdx)');

fprintf('\nCURRENT PHASE ANGLE SIGNALS:\n');
disp(names(currAngleIdx)');

fprintf('\nPOSSIBLE DIRECT POWER SIGNALS:\n');
disp(names(powerIdx)');

%% Print ranges for each required signal

selectedIdx = freqIdx | voltIdx | currIdx | ...
              voltAngleIdx | currAngleIdx | powerIdx;

fprintf('\n--- RAW DATA VALUE RANGES ---\n');

for k = find(selectedIdx)
    colName = T.Properties.VariableNames{k};
    x = T.(colName);

    if isnumeric(x)
        x = double(x);
        validX = x(isfinite(x));

        if ~isempty(validX)
            fprintf('%-28s Min=%g Max=%g Mean=%g\n', ...
                colName, min(validX), max(validX), mean(validX));
        else
            fprintf('%-28s No finite numeric values\n', colName);
        end
    else
        fprintf('%-28s Is not numeric\n', colName);
    end
end

fprintf('\nSTEP 2 COMPLETED.\n');



%% STEP 3: Raw Signal Analysis

dataFolder = ...
    'D:\MATLAB CODE\PMU Dataset';

files = dir(fullfile(dataFolder, 'sigId-*-PMU.csv'));

if isempty(files)
    error('No PMU CSV files found.');
end

% [FIX] Sort so that "first file" is the same in every step
[~, order] = sort({files.name});
files = files(order);

% Analyze the first file only
T = readtable(fullfile(dataFolder, files(1).name), ...
    'VariableNamingRule', 'preserve');

names = string(T.Properties.VariableNames);
lowerNames = lower(names);

% Identify signals using the actual column naming convention
freqIdx = endsWith(lowerNames, ".f");

voltIdx = endsWith(lowerNames, ...
    [".va_m", ".vb_m", ".vc_m"]);

currIdx = endsWith(lowerNames, ...
    [".ia_m", ".ib_m", ".ic_m"]);

voltAngleIdx = endsWith(lowerNames, ...
    [".va_a", ".vb_a", ".vc_a"]);

currAngleIdx = endsWith(lowerNames, ...
    [".ia_a", ".ib_a", ".ic_a"]);

%% Display signal statistics

selectedIdx = freqIdx | voltIdx | currIdx | ...
              voltAngleIdx | currAngleIdx;

fprintf('File: %s\n', files(1).name);
fprintf('Rows: %d\n\n', height(T));

fprintf('%-30s %-14s %-14s %-14s\n', ...
    'Signal', 'Minimum', 'Maximum', 'Mean');

for k = find(selectedIdx)
    x = T.(T.Properties.VariableNames{k});

    if isnumeric(x)
        x = double(x);
        x = x(isfinite(x));

        if ~isempty(x)
            fprintf('%-30s %-14.6g %-14.6g %-14.6g\n', ...
                names(k), min(x), max(x), mean(x));
        end
    end
end

%% Check missing and non-finite values

fprintf('\n--- Missing/non-finite values ---\n');

for k = find(selectedIdx)
    x = T.(T.Properties.VariableNames{k});

    if isnumeric(x)
        fprintf('%-30s Missing/Nonfinite = %d\n', ...
            names(k), sum(~isfinite(double(x))));
    end
end

%% Plot representative raw signals

% [FIX] Guard against a missing signal group
plotGroups = {freqIdx, voltIdx, currIdx};
plotTitles = {'Frequency - First PMU', ...
              'Voltage Magnitude - First PMU', ...
              'Current Magnitude - First PMU'};

figure('Name', 'Raw PMU Signals');

for g = 1:3
    subplot(3,1,g);
    colIdx = find(plotGroups{g}, 1);

    if ~isempty(colIdx)
        plot(double(T{:, colIdx}), 'LineWidth', 1);
        title([plotTitles{g} ' (' char(names(colIdx)) ')'], ...
            'Interpreter', 'none');
    else
        title([plotTitles{g} ' - not available']);
    end

    ylabel('Raw value');
    grid on;
end
xlabel('Sample Index');

fprintf('\nSTEP 3 COMPLETED.\n');


%% STEP 4: Select Target Signals (signals-only copy)
% [FIX] Original Step-4 removed every row that had ANY non-finite value.
%       Because some columns (e.g. Hydro2Unit1.vb_m, Hydro2Unit2.vb_m) are
%       completely empty, that rule removed almost all rows.
%       Now:
%         * columns with NO finite values are dropped (and reported)
%         * only rows with invalid Time are removed
%         * remaining missing values are preserved (not replaced)
%       Output goes to a SEPARATE folder so Step-8 cannot overwrite it.

dataFolder = ...
    'D:\MATLAB CODE\PMU Dataset';

outputFolder = fullfile(dataFolder, 'Step4_SignalsOnly');   % [FIX]

if ~exist(outputFolder, 'dir')
    mkdir(outputFolder);
end

files = dir(fullfile(dataFolder, 'sigId-*-PMU.csv'));

if isempty(files)
    error('No PMU CSV files found.');
end

[~, order] = sort({files.name});                           % [FIX]
files = files(order);

summaryData = table();

for f = 1:numel(files)

    fprintf('\nProcessing %s\n', files(f).name);

    inputFile = fullfile(dataFolder, files(f).name);

    T = readtable(inputFile, ...
        'VariableNamingRule', 'preserve');

    names = string(T.Properties.VariableNames);
    lowerNames = lower(names);

    % Select frequency, voltage/current magnitudes and angles
    freqIdx = endsWith(lowerNames, ".f");

    voltIdx = endsWith(lowerNames, ...
        [".va_m", ".vb_m", ".vc_m"]);

    currIdx = endsWith(lowerNames, ...
        [".ia_m", ".ib_m", ".ic_m"]);

    voltAngleIdx = endsWith(lowerNames, ...
        [".va_a", ".vb_a", ".vc_a"]);

    currAngleIdx = endsWith(lowerNames, ...
        [".ia_a", ".ib_a", ".ic_a"]);

    signalIdx = freqIdx | voltIdx | currIdx | ...
                voltAngleIdx | currAngleIdx;

    if ~any(signalIdx)
        warning('No target signals found in %s.', files(f).name);
        continue;
    end

    % [FIX] Drop selected columns that contain no finite values
    emptyIdx = false(size(signalIdx));

    for j = find(signalIdx)
        x = T.(T.Properties.VariableNames{j});

        if ~isnumeric(x)
            error('Signal %s is not numeric in %s.', ...
                T.Properties.VariableNames{j}, files(f).name);
        end

        emptyIdx(j) = ~any(isfinite(double(x)));
    end

    droppedNames = names(signalIdx & emptyIdx);
    signalIdx = signalIdx & ~emptyIdx;

    if ~isempty(droppedNames)
        fprintf('Dropped empty columns: %s\n', ...
            strjoin(droppedNames, ', '));
    end

    % Keep only selected signals and Time
    timeIdx = strcmpi(names, "Time");
    keepIdx = signalIdx | timeIdx;

    C = T(:, keepIdx);
    rowsBefore = height(C);

    % [FIX] Remove only rows with invalid Time
    if any(timeIdx)
        timeData = C.(T.Properties.VariableNames{find(timeIdx,1)});

        if isnumeric(timeData)
            C = C(isfinite(double(timeData)), :);
        end
    else
        warning('Time column missing in %s.', files(f).name);
    end

    rowsAfter = height(C);

    % Count remaining missing signal values (preserved, not replaced)
    sigCols = setdiff(C.Properties.VariableNames, {'Time'}, 'stable');
    missingCount = 0;

    for j = 1:numel(sigCols)
        missingCount = missingCount + ...
            sum(~isfinite(double(C.(sigCols{j}))));
    end

    % Save signals-only data separately
    [~, baseName, ~] = fileparts(files(f).name);
    outputFile = fullfile(outputFolder, ...
        [baseName, '_cleaned.csv']);

    writetable(C, outputFile);

    % Save processing summary
    newRow = table( ...
        string(files(f).name), ...
        rowsBefore, ...
        rowsAfter, ...
        rowsBefore - rowsAfter, ...
        numel(droppedNames), ...
        missingCount, ...
        'VariableNames', ...
        {'FileName','RowsBefore','RowsAfter','RowsRemoved', ...
         'EmptyColumnsDropped','MissingSignalValues'});

    summaryData = [summaryData; newRow]; %#ok<AGROW>

    fprintf('Rows before: %d\n', rowsBefore);
    fprintf('Rows after:  %d\n', rowsAfter);
    fprintf('Rows removed: %d\n', rowsBefore - rowsAfter);
    fprintf('Missing values preserved: %d\n', missingCount);
end

summaryFile = fullfile(outputFolder, ...
    'Step4_Cleaning_Summary.csv');

writetable(summaryData, summaryFile);

fprintf('\nSTEP 4 COMPLETED.\n');
fprintf('Signals-only files saved in:\n%s\n', outputFolder);




%% STEP 5: Prepare Three-Phase Power Calculations
% [ADDED] Angle-unit detection, wrapped angle difference and per-phase /
%         total active (P) and reactive (Q) power.
%         P = |V||I|cos(phi), Q = |V||I|sin(phi), phi = angV - angI.
%         Assumes RMS phasor magnitudes; units = (V unit) x (I unit).

dataFolder = ...
    'D:\MATLAB CODE\PMU Dataset';

cleanFolder = fullfile(dataFolder, 'Step4_SignalsOnly');    % [FIX]
outputFolder = fullfile(dataFolder, 'Step5_PowerPreparation');

if ~exist(outputFolder, 'dir')
    mkdir(outputFolder);
end

files = dir(fullfile(cleanFolder, '*_cleaned.csv'));

if isempty(files)
    error('No cleaned files found. Run Step 4 first.');
end

[~, order] = sort({files.name});
files = files(order);

% PMU names and phase labels
pmus = {'BESS', 'Hydro1_Diesel_Line', ...
        'Hydro2Unit1', 'Hydro2Unit2'};

phases = {'a', 'b', 'c'};

angleUnitSummary = table();

for f = 1:numel(files)

    fprintf('\nProcessing %s\n', files(f).name);

    T = readtable(fullfile(cleanFolder, files(f).name), ...
        'VariableNamingRule', 'preserve');

    names = T.Properties.VariableNames;
    N = height(T);

    % [ADDED] Detect angle unit from all phase-angle columns
    angCols = names(endsWith(lower(names), ...
        {'.va_a','.vb_a','.vc_a','.ia_a','.ib_a','.ic_a'}));

    maxAngle = 0;

    for c = 1:numel(angCols)
        a = double(T.(angCols{c}));
        a = a(isfinite(a));

        if ~isempty(a)
            maxAngle = max(maxAngle, max(abs(a)));
        end
    end

    if maxAngle > (2*pi + 0.5)
        toRad = pi/180;
        angleUnit = "degrees";
    else
        toRad = 1;
        angleUnit = "radians";
    end

    fprintf('Angle unit detected: %s (max |angle| = %.4g)\n', ...
        angleUnit, maxAngle);

    angleUnitSummary = [angleUnitSummary; table( ...
        string(files(f).name), angleUnit, maxAngle, ...
        'VariableNames', {'FileName','AngleUnit','MaxAbsAngle'})]; %#ok<AGROW>

    % Output table retains the original sample sequence
    P = table((1:N)', 'VariableNames', {'SampleIndex'});

    timeIdx = find(strcmpi(names, 'Time'), 1);
    if ~isempty(timeIdx)
        P.Time = T{:, timeIdx};
    end

    for p = 1:numel(pmus)

        pmu = pmus{p};
        safePMU = matlab.lang.makeValidName(pmu);

        Ptotal = zeros(N, 1);
        Qtotal = zeros(N, 1);
        phasesUsed = 0;

        for ph = 1:numel(phases)

            phase = phases{ph};

            vMagName = [pmu '.v' phase '_m'];
            iMagName = [pmu '.i' phase '_m'];

            vAngName = [pmu '.v' phase '_a'];
            iAngName = [pmu '.i' phase '_a'];

            required = {vMagName, iMagName, ...
                        vAngName, iAngName};

            if all(ismember(required, names))

                vMag = double(T.(vMagName));
                iMag = double(T.(iMagName));
                vAng = double(T.(vAngName));
                iAng = double(T.(iAngName));

                % [ADDED] Wrapped power-factor angle in radians [-pi, pi]
                phi = angle(exp(1i * (vAng - iAng) * toRad));

                Pph = vMag .* iMag .* cos(phi);
                Qph = vMag .* iMag .* sin(phi);

                tag = upper(phase);

                P.([safePMU '_V' tag]) = vMag;
                P.([safePMU '_I' tag]) = iMag;
                P.([safePMU '_Vang' tag '_raw']) = vAng;
                P.([safePMU '_Iang' tag '_raw']) = iAng;
                P.([safePMU '_Phi' tag '_rad']) = phi;
                P.([safePMU '_P' tag]) = Pph;
                P.([safePMU '_Q' tag]) = Qph;

                Ptotal = Ptotal + Pph;
                Qtotal = Qtotal + Qph;
                phasesUsed = phasesUsed + 1;

            else
                fprintf('Missing signals for %s phase %s\n', ...
                    pmu, phase);
            end
        end

        % [ADDED] Three-phase total only when all three phases exist
        if phasesUsed == 3
            P.([safePMU '_P_total']) = Ptotal;
            P.([safePMU '_Q_total']) = Qtotal;
        else
            fprintf('%s: total P/Q not computed (%d of 3 phases available)\n', ...
                pmu, phasesUsed);
        end
    end

    [~, baseName, ~] = fileparts(files(f).name);

    outputFile = fullfile(outputFolder, ...
        [baseName '_power_prep.csv']);

    writetable(P, outputFile);

    fprintf('Saved: %s\n', outputFile);
end

writetable(angleUnitSummary, fullfile(outputFolder, ...
    'Step5_AngleUnitSummary.csv'));

fprintf('\nSTEP 5 COMPLETED.\n');
fprintf('Output folder: %s\n', outputFolder);




%% STEP 6: Validate PMU Signals Before Power Calculation

dataFolder = ...
    'D:\MATLAB CODE\PMU Dataset';

cleanFolder = fullfile(dataFolder, 'Step4_SignalsOnly');    % [FIX]

files = dir(fullfile(cleanFolder, '*_cleaned.csv'));

if isempty(files)
    error('Cleaned files not found. Run Step 4 first.');
end

[~, order] = sort({files.name});
files = files(order);

% Validate first cleaned file
T = readtable(fullfile(cleanFolder, files(1).name), ...
    'VariableNamingRule', 'preserve');

names = string(T.Properties.VariableNames);

fprintf('File: %s\n', files(1).name);
fprintf('Rows: %d\n\n', height(T));

%% Check Time column

timeIdx = find(strcmpi(names, 'Time'), 1);

if isempty(timeIdx)
    fprintf('Time column not found in cleaned file.\n');
else
    timeData = T.(T.Properties.VariableNames{timeIdx});

    fprintf('Time column data type: %s\n', class(timeData));

    if isnumeric(timeData)
        dt = diff(double(timeData));
        dt = dt(isfinite(dt));

        if ~isempty(dt)
            fprintf('Time difference min: %.8g\n', min(dt));
            fprintf('Time difference max: %.8g\n', max(dt));
            fprintf('Time difference median: %.8g\n', median(dt));

            % [ADDED] Sampling-rate and time-order checks
            fprintf('Estimated sampling rate: %.6g samples per time unit\n', ...
                1 / median(dt));
            fprintf('Non-increasing time steps: %d\n', sum(dt <= 0));
        end
    else
        fprintf('Time is not numeric; inspect its format before calculating sampling intervals.\n');
    end
end

%% Check phase-angle ranges and voltage/current ranges

for k = 1:numel(names)

    colName = char(names(k));
    lowerName = lower(colName);

    isTarget = endsWith(lowerName, '.f') || ...
        endsWith(lowerName, ...
        {'.va_m','.vb_m','.vc_m', ...
         '.ia_m','.ib_m','.ic_m', ...
         '.va_a','.vb_a','.vc_a', ...
         '.ia_a','.ib_a','.ic_a'});

    if ~isTarget
        continue;
    end

    x = T.(colName);

    if ~isnumeric(x)
        fprintf('%s: non-numeric\n', colName);
        continue;
    end

    x = double(x);
    x = x(isfinite(x));

    if isempty(x)
        fprintf('%s: no finite values\n', colName);
        continue;
    end

    fprintf('%-30s Min=%g Max=%g Mean=%g\n', ...
        colName, min(x), max(x), mean(x));
end

%% Check for required signal pairs

pmus = {'BESS','Hydro1_Diesel_Line', ...
        'Hydro2Unit1','Hydro2Unit2'};

phases = {'a','b','c'};

fprintf('\n--- REQUIRED SIGNAL PAIR CHECK ---\n');

for p = 1:numel(pmus)

    for q = 1:numel(phases)

        pmu = pmus{p};
        ph = phases{q};

        required = { ...
            [pmu '.v' ph '_m'], ...
            [pmu '.i' ph '_m'], ...
            [pmu '.v' ph '_a'], ...
            [pmu '.i' ph '_a']};

        available = all(ismember(required, ...
            T.Properties.VariableNames));

        fprintf('%s phase %s: Available = %d\n', ...
            pmu, ph, available);
    end
end

fprintf('\nSTEP 6 VALIDATION COMPLETED.\n');


%% STEP 7: Original vs Step-4 Output Diagnostics          % [FIX] header added

dataFolder = ...
    'D:\MATLAB CODE\PMU Dataset';

originalFile = fullfile(dataFolder, ...
    'sigId-6001-PMU.csv');

cleanFile = fullfile(dataFolder, ...
    'Step4_SignalsOnly', ...                              % [FIX]
    'sigId-6001-PMU_cleaned.csv');

if ~isfile(originalFile) || ~isfile(cleanFile)
    error('Step 7 input file missing. Check sigId-6001 files.');
end

%% Read original file
Traw = readtable(originalFile, ...
    'VariableNamingRule', 'preserve');

fprintf('ORIGINAL FILE\n');
fprintf('Rows: %d\n', height(Traw));
fprintf('Columns: %d\n', width(Traw));

%% Check original signal values
names = string(Traw.Properties.VariableNames);
signalIdx = ~strcmpi(names, "Time");

fprintf('\nOriginal file: non-finite values per signal\n');

for k = find(signalIdx)
    x = Traw.(Traw.Properties.VariableNames{k});

    if isnumeric(x)
        fprintf('%-28s %d\n', ...
            Traw.Properties.VariableNames{k}, ...
            sum(~isfinite(double(x))));
    end
end

%% Read cleaned file
Tclean = readtable(cleanFile, ...
    'VariableNamingRule', 'preserve');

fprintf('\nSTEP-4 SIGNALS-ONLY FILE\n');
fprintf('Rows: %d\n', height(Tclean));
fprintf('Columns: %d\n', width(Tclean));
fprintf('Rows retained: %.2f%%\n', ...
    100 * height(Tclean) / max(height(Traw), 1));

%% Inspect first 10 original rows
fprintf('\nFirst 10 rows of original data:\n');
disp(Traw(1:min(10,height(Traw)), ...
    1:min(8,width(Traw))));

fprintf('\nSTEP 7 DIAGNOSTICS COMPLETED.\n');




%% STEP 8: Corrected PMU Data Cleaning (ALL columns)
% Output folder 'Step4_Cleaned' is used by every step from Step 9 onward.

dataFolder = ...
    'D:\MATLAB CODE\PMU Dataset';

outputFolder = fullfile(dataFolder, 'Step4_Cleaned');

if ~exist(outputFolder, 'dir')
    mkdir(outputFolder);
end

files = dir(fullfile(dataFolder, 'sigId-*-PMU.csv'));

if isempty(files)
    error('No original PMU CSV files found.');
end

[~, order] = sort({files.name});                           % [FIX]
files = files(order);

summaryData = table();

for f = 1:numel(files)

    inputFile = fullfile(dataFolder, files(f).name);

    T = readtable(inputFile, ...
        'VariableNamingRule', 'preserve');

    rowsBefore = height(T);

    % Preserve rows; remove only rows with invalid Time
    timeIdx = find(strcmpi( ...
        T.Properties.VariableNames, 'Time'), 1);

    if isempty(timeIdx)
        error('Time column missing in %s.', files(f).name);
    end

    timeData = T.(T.Properties.VariableNames{timeIdx});

    if isnumeric(timeData)
        validTime = isfinite(double(timeData));
        Tclean = T(validTime, :);
    else
        % Do not remove rows if Time needs separate interpretation
        warning('Time is not numeric in %s; rows kept unchanged.', ...
            files(f).name);
        Tclean = T;
    end

    rowsAfter = height(Tclean);

    % Count missing/non-finite values in numeric signals
    names = Tclean.Properties.VariableNames;
    signalIdx = ~strcmpi(names, 'Time');

    missingCount = 0;

    for k = find(signalIdx)
        x = Tclean.(names{k});

        if isnumeric(x)
            missingCount = missingCount + ...
                sum(~isfinite(double(x)));
        end
    end

    [~, baseName, ~] = fileparts(files(f).name);

    outputFile = fullfile(outputFolder, ...
        [baseName '_cleaned.csv']);

    % Preserve missing values; do not replace them with zero
    writetable(Tclean, outputFile);

    newRow = table( ...
        string(files(f).name), ...
        rowsBefore, ...
        rowsAfter, ...
        missingCount, ...
        'VariableNames', ...
        {'FileName','RowsBefore','RowsAfter', ...
         'MissingSignalValues'});

    summaryData = [summaryData; newRow]; %#ok<AGROW>

    fprintf('%s | Before: %d | After: %d | Missing values: %d\n', ...
        files(f).name, rowsBefore, rowsAfter, missingCount);
end

summaryFile = fullfile(outputFolder, ...
    'Step8_Cleaning_Summary.csv');

writetable(summaryData, summaryFile);

fprintf('\nCorrected cleaning completed.\n');
fprintf('Output folder: %s\n', outputFolder);
fprintf('Summary file: %s\n', summaryFile);



%% STEP 9: Signal Availability Analysis

dataFolder = ...
    'D:\MATLAB CODE\PMU Dataset';

outputFolder = fullfile(dataFolder, 'Step4_Cleaned');

files = dir(fullfile(outputFolder, '*_cleaned.csv'));

if isempty(files)
    error('Cleaned CSV files not found. Run Step 8 first.');
end

[~, order] = sort({files.name});
files = files(order);

% Use first file to identify signal names
T0 = readtable(fullfile(outputFolder, files(1).name), ...
    'VariableNamingRule', 'preserve');

allNames = T0.Properties.VariableNames;
signalNames = allNames(~strcmpi(allNames, 'Time'));

nFiles = numel(files);
nSignals = numel(signalNames);

% One row per file-signal combination
totalRows = nFiles * nSignals;

FileName = strings(totalRows, 1);
SignalName = strings(totalRows, 1);
TotalSamples = zeros(totalRows, 1);
ValidSamples = zeros(totalRows, 1);
MissingSamples = zeros(totalRows, 1);
ValidPercent = zeros(totalRows, 1);

r = 0;

for f = 1:nFiles

    filePath = fullfile(outputFolder, files(f).name);

    T = readtable(filePath, ...
        'VariableNamingRule', 'preserve');

    fprintf('Checking %s\n', files(f).name);

    for s = 1:nSignals

        r = r + 1;
        col = signalNames{s};

        FileName(r) = string(files(f).name);
        SignalName(r) = string(col);
        TotalSamples(r) = height(T);

        if ismember(col, T.Properties.VariableNames)

            x = T.(col);

            if isnumeric(x) || islogical(x)
                valid = isfinite(double(x));
            else
                valid = ~ismissing(x);
            end

            ValidSamples(r) = sum(valid);
            MissingSamples(r) = height(T) - sum(valid);

            if height(T) > 0
                ValidPercent(r) = ...
                    100 * sum(valid) / height(T);
            end
        else
            ValidSamples(r) = 0;
            MissingSamples(r) = height(T);
            ValidPercent(r) = 0;
        end
    end
end

%% Create detailed report

Availability = table( ...
    FileName, SignalName, TotalSamples, ...
    ValidSamples, MissingSamples, ValidPercent);

detailFile = fullfile(outputFolder, ...
    'Step9_SignalAvailability.csv');

writetable(Availability, detailFile);

%% Summary for each signal across all files

Signal = strings(nSignals, 1);
TotalAllFiles = zeros(nSignals, 1);
ValidAllFiles = zeros(nSignals, 1);
MissingAllFiles = zeros(nSignals, 1);
ValidPercentAll = zeros(nSignals, 1);

for s = 1:nSignals

    idx = Availability.SignalName == string(signalNames{s});

    Signal(s) = string(signalNames{s});
    TotalAllFiles(s) = sum(Availability.TotalSamples(idx));
    ValidAllFiles(s) = sum(Availability.ValidSamples(idx));
    MissingAllFiles(s) = sum(Availability.MissingSamples(idx));

    if TotalAllFiles(s) > 0
        ValidPercentAll(s) = ...
            100 * ValidAllFiles(s) / TotalAllFiles(s);
    end
end

SignalSummary = table( ...
    Signal, TotalAllFiles, ValidAllFiles, ...
    MissingAllFiles, ValidPercentAll);

summaryFile = fullfile(outputFolder, ...
    'Step9_SignalSummary.csv');

writetable(SignalSummary, summaryFile);

%% Display signals with most usable data

SignalSummary = sortrows( ...
    SignalSummary, 'ValidPercentAll', 'descend');

fprintf('\n--- SIGNAL AVAILABILITY SUMMARY ---\n');
disp(SignalSummary);

% [ADDED] Report completely unavailable signals
fprintf('\nSignals with 0%% valid data (excluded from analysis):\n');
disp(SignalSummary.Signal(SignalSummary.ValidPercentAll == 0));

fprintf('\nDetailed report saved:\n%s\n', detailFile);
fprintf('\nSignal summary saved:\n%s\n', summaryFile);
fprintf('\nSTEP 9 COMPLETED.\n');



%% STEP 10: Signal Statistics                              % [FIX] header added

dataFolder = ...
    'D:\MATLAB CODE\PMU Dataset';

inputFolder = fullfile(dataFolder, 'Step4_Cleaned');
outputFile = fullfile(inputFolder, 'Step10_SignalStatistics.csv');

files = dir(fullfile(inputFolder, '*_cleaned.csv'));

if isempty(files)
    error('No cleaned CSV files found in Step4_Cleaned.');
end

[~, order] = sort({files.name});
files = files(order);

% Select only frequency, voltage magnitude and current magnitude
% signals. Exclude phase angles and unavailable phase-B magnitudes.
allRows = {};

for k = 1:numel(files)

    fprintf('Processing %s\n', files(k).name);

    T = readtable(fullfile(inputFolder, files(k).name), ...
        'VariableNamingRule', 'preserve');

    names = T.Properties.VariableNames;

    for j = 1:numel(names)

        signal = names{j};
        lowerSignal = lower(signal);

        isFrequency = endsWith(lowerSignal, '.f');
        isVoltageMagnitude = ...
            endsWith(lowerSignal, '.va_m') || ...
            endsWith(lowerSignal, '.vb_m') || ...
            endsWith(lowerSignal, '.vc_m');

        isCurrentMagnitude = ...
            endsWith(lowerSignal, '.ia_m') || ...
            endsWith(lowerSignal, '.ib_m') || ...
            endsWith(lowerSignal, '.ic_m');

        if ~(isFrequency || isVoltageMagnitude || isCurrentMagnitude)
            continue;
        end

        % Exclude phase-B magnitudes already identified as
        % completely unavailable in the dataset summary.
        if strcmpi(signal, 'Hydro2Unit1.vb_m') || ...
           strcmpi(signal, 'Hydro2Unit2.vb_m')
            continue;
        end

        x = T.(signal);

        if ~(isnumeric(x) || islogical(x))
            continue;
        end

        x = double(x);
        x = x(isfinite(x));

        if isempty(x)
            validCount = 0;
            meanValue = NaN;
            stdValue = NaN;
            minValue = NaN;
            maxValue = NaN;
            medValue = NaN;
            robustScale = NaN;
        else
            validCount = numel(x);
            meanValue = mean(x);
            stdValue = std(x);
            minValue = min(x);
            maxValue = max(x);
            medValue = median(x);                          % [ADDED]
            robustScale = 1.4826 * median(abs(x - medValue)); % [ADDED]
        end

        allRows(end+1,:) = { ...
            files(k).name, signal, validCount, ...
            meanValue, stdValue, minValue, maxValue, ...
            medValue, robustScale}; %#ok<SAGROW>
    end
end

Stats = cell2table(allRows, 'VariableNames', { ...
    'FileName', 'Signal', 'ValidCount', ...
    'Mean', 'StdDev', 'Minimum', 'Maximum', ...
    'Median', 'RobustScale'});

writetable(Stats, outputFile);

fprintf('\nSTEP 10 COMPLETED.\n');
fprintf('Statistics saved to:\n%s\n', outputFile);

% Display a small sample
disp(Stats(1:min(20,height(Stats)), :));



%% STEP 11: Robust Deviation Summary (exploratory)        % [FIX] header added
% Note: global median/MAD over the whole file (non-causal). This is used
% only for exploration; the final detector uses a causal baseline.

dataFolder = ...
    'D:\MATLAB CODE\PMU Dataset';

inputFolder = fullfile(dataFolder, 'Step4_Cleaned');
outputFile = fullfile(inputFolder, ...
    'Step11_DeviationSummary.csv');

files = dir(fullfile(inputFolder, '*_cleaned.csv'));

if isempty(files)
    error('No cleaned CSV files found.');
end

[~, order] = sort({files.name});
files = files(order);

threshold = 3.5;
results = {};

for k = 1:numel(files)

    fprintf('Analyzing %s\n', files(k).name);

    T = readtable(fullfile(inputFolder, files(k).name), ...
        'VariableNamingRule', 'preserve');

    names = T.Properties.VariableNames;

    for j = 1:numel(names)

        signal = names{j};
        s = lower(signal);

        % Analyze frequency, voltage magnitude and current magnitude.
        isFrequency = endsWith(s, '.f');

        isVoltage = ...
            endsWith(s, '.va_m') || ...
            endsWith(s, '.vb_m') || ...
            endsWith(s, '.vc_m');

        isCurrent = ...
            endsWith(s, '.ia_m') || ...
            endsWith(s, '.ib_m') || ...
            endsWith(s, '.ic_m');

        if ~(isFrequency || isVoltage || isCurrent)
            continue;
        end

        x = T.(signal);

        if ~(isnumeric(x) || islogical(x))
            continue;
        end

        x = double(x);
        validMask = isfinite(x);
        xValid = x(validMask);

        n = numel(xValid);

        if n < 2
            continue;
        end

        % Robust baseline and spread
        baseline = median(xValid);
        absDeviation = abs(xValid - baseline);
        MAD = median(absDeviation);
        robustSigma = 1.4826 * MAD;

        maxAbsDeviation = max(absDeviation);

        % [FIX] If MAD = 0, use standard deviation instead of flagging
        %       every value that differs from the median.
        if robustSigma > 0
            scale = robustSigma;
            scaleMethod = "MAD";
        else
            scale = std(xValid);
            scaleMethod = "STD_fallback";
        end

        if scale > 0
            robustZ = absDeviation ./ scale;
            flaggedCount = sum(robustZ > threshold);
            maxRobustZ = max(robustZ);
        else
            % Constant signal: nothing to flag
            flaggedCount = 0;
            maxRobustZ = NaN;
            scaleMethod = "Constant_signal";
        end

        flagPercent = 100 * flaggedCount / n;

        results(end+1,:) = { ...
            files(k).name, signal, n, baseline, MAD, ...
            maxAbsDeviation, maxRobustZ, ...
            flaggedCount, flagPercent, scaleMethod}; %#ok<SAGROW>
    end
end

Summary = cell2table(results, 'VariableNames', { ...
    'FileName', 'Signal', 'ValidCount', 'MedianBaseline', ...
    'MAD', 'MaxAbsDeviation', 'MaxRobustZ', ...
    'FlaggedSamples', 'FlaggedPercent', 'ScaleMethod'});

writetable(Summary, outputFile);

fprintf('\nSTEP 11 COMPLETED.\n');
fprintf('Summary saved to:\n%s\n', outputFile);

% Show the largest flagged counts for inspection.
Summary = sortrows(Summary, ...
    'FlaggedSamples', 'descend');

disp(Summary(1:min(25,height(Summary)), :));



%% STEP 12: Plot Flagged Signals                           % [FIX] header added

dataFolder = ...
    'D:\MATLAB CODE\PMU Dataset';

inputFolder = fullfile(dataFolder, 'Step4_Cleaned');
plotFolder = fullfile(inputFolder, 'Step12_Plots');

if ~exist(plotFolder, 'dir')
    mkdir(plotFolder);
end

% Selected signals based on Step 11 results
cases = {
    'sigId-6012-PMU_cleaned.csv', ...
        {'BESS.ia_m','BESS.ib_m','BESS.ic_m','BESS.vb_m','BESS.f'};
    'sigId-6001-PMU_cleaned.csv', ...
        {'BESS.ic_m','BESS.va_m','BESS.f'}
};

threshold = 3.5;

for k = 1:size(cases,1)

    fileName = cases{k,1};
    signals = cases{k,2};
    filePath = fullfile(inputFolder, fileName);

    if ~isfile(filePath)
        warning('File not found: %s', filePath);
        continue;
    end

    T = readtable(filePath, ...
        'VariableNamingRule', 'preserve');

    timeIndex = find(strcmpi( ...
        T.Properties.VariableNames, 'Time'), 1);

    if isempty(timeIndex)
        warning('Time column missing in %s', fileName);
        continue;
    end

    time = T{:,timeIndex};

    if ~isnumeric(time)
        warning('Time is not numeric in %s', fileName);
        continue;
    end

    time = double(time);

    figure('Name', fileName, ...
        'Color', 'w', 'Position', [100 100 1100 800]);

    plottedCount = 0;

    for j = 1:numel(signals)

        signal = signals{j};
        idx = find(strcmp(T.Properties.VariableNames, signal), 1);

        if isempty(idx)
            fprintf('Signal not found: %s\n', signal);
            continue;
        end

        x = T{:,idx};

        if ~isnumeric(x)
            continue;
        end

        x = double(x);
        valid = isfinite(time) & isfinite(x);

        if nnz(valid) < 2
            continue;
        end

        tv = time(valid);
        xv = x(valid);

        baseline = median(xv);
        deviation = abs(xv - baseline);
        madValue = median(deviation);
        robustSigma = 1.4826 * madValue;

        % [FIX] Same scale rule as Step 11
        if robustSigma > 0
            scale = robustSigma;
        else
            scale = std(xv);
        end

        if scale > 0
            flagged = deviation ./ scale > threshold;
        else
            flagged = false(size(xv));
        end

        plottedCount = plottedCount + 1;
        subplot(numel(signals), 1, plottedCount);

        plot(tv, xv, 'b-', 'LineWidth', 0.8);
        hold on;

        yline(baseline, 'k--', 'Median baseline');

        if any(flagged)
            plot(tv(flagged), xv(flagged), ...
                'r.', 'MarkerSize', 5);
        end

        grid on;
        ylabel(signal, 'Interpreter', 'none');

        if plottedCount == 1
            title(fileName, 'Interpreter', 'none');
        end

        if plottedCount == numel(signals)
            xlabel('Time (as recorded in CSV)');
        end

        hold off;
    end

    if plottedCount == 0
        close(gcf);
        continue;
    end

    % Save figure for later inspection
    [~, baseName, ~] = fileparts(fileName);
    safeSave(gcf, fullfile(plotFolder, ...
        [baseName '_signal_plots.png']));                % [FIX]
    close(gcf);

    fprintf('Saved plots for %s\n', fileName);
end

fprintf('\nSTEP 12 COMPLETED.\n');
fprintf('Plots saved in:\n%s\n', plotFolder);



%% STEP 13: Candidate Event Extraction                     % [FIX] header added

dataFolder = ...
    'D:\MATLAB CODE\PMU Dataset';

inputFolder = fullfile(dataFolder, 'Step4_Cleaned');
outputFile = fullfile(inputFolder, ...
    'Step13_CandidateEvents.csv');

filesToAnalyze = {
    'sigId-6001-PMU_cleaned.csv';
    'sigId-6012-PMU_cleaned.csv'
};

signalsToAnalyze = {
    'BESS.f';
    'BESS.va_m';
    'BESS.vb_m';
    'BESS.vc_m';
    'BESS.ia_m';
    'BESS.ib_m';
    'BESS.ic_m'
};

threshold = 3.5;

% Join flagged samples separated by at most this many sample rows.
% This is a row count, not a time duration.
maxGapRows = 2;

events = {};

for k = 1:numel(filesToAnalyze)

    fileName = filesToAnalyze{k};
    filePath = fullfile(inputFolder, fileName);

    if ~isfile(filePath)
        warning('File not found: %s', fileName);
        continue;
    end

    T = readtable(filePath, ...
        'VariableNamingRule', 'preserve');

    timeIdx = find(strcmpi( ...
        T.Properties.VariableNames, 'Time'), 1);

    if isempty(timeIdx)
        warning('No Time column in %s', fileName);
        continue;
    end

    time = T{:,timeIdx};

    if ~isnumeric(time)
        warning('Time is not numeric in %s', fileName);
        continue;
    end

    time = double(time);

    for j = 1:numel(signalsToAnalyze)

        signal = signalsToAnalyze{j};

        sigIdx = find(strcmp( ...
            T.Properties.VariableNames, signal), 1);

        if isempty(sigIdx)
            continue;
        end

        x = T{:,sigIdx};

        if ~isnumeric(x)
            continue;
        end

        x = double(x);
        valid = isfinite(time) & isfinite(x);
        validRows = find(valid);
        xv = x(valid);

        if numel(xv) < 2
            continue;
        end

        baseline = median(xv);
        deviation = abs(xv - baseline);
        madValue = median(deviation);
        robustSigma = 1.4826 * madValue;

        % [FIX] Same scale rule as Step 11
        if robustSigma > 0
            scale = robustSigma;
        else
            scale = std(xv);
        end

        if scale > 0
            flagged = deviation ./ scale > threshold;
        else
            flagged = false(size(xv));
        end

        flaggedRows = validRows(flagged);

        if isempty(flaggedRows)
            continue;
        end

        % Group nearby flagged row indices.
        groupStart = 1;

        for q = 2:(numel(flaggedRows)+1)

            if q <= numel(flaggedRows) && ...
                    flaggedRows(q) - flaggedRows(q-1) ...
                    <= maxGapRows + 1
                continue;
            end

            rows = flaggedRows(groupStart:q-1);

            startRow = rows(1);
            endRow = rows(end);

            eventValues = x(rows);
            peakDeviation = max(abs(eventValues - baseline));

            startTime = time(startRow);
            endTime = time(endRow);
            durationRecorded = endTime - startTime;

            events(end+1,:) = { ...
                fileName, signal, startRow, endRow, ...
                startTime, endTime, durationRecorded, ...
                numel(rows), baseline, peakDeviation}; %#ok<SAGROW>

            groupStart = q;
        end
    end
end

if isempty(events)
    warning('No candidate events found.');
else
    EventTable = cell2table(events, 'VariableNames', { ...
        'FileName', 'Signal', 'StartRow', 'EndRow', ...
        'StartTime', 'EndTime', 'DurationRecorded', ...
        'FlaggedSampleCount', 'MedianBaseline', ...
        'PeakAbsoluteDeviation'});

    EventTable = sortrows(EventTable, ...
        {'FileName','StartTime'});

    writetable(EventTable, outputFile);

    fprintf('\nSTEP 13 COMPLETED.\n');
    fprintf('Candidate events saved to:\n%s\n', outputFile);

    disp(EventTable(1:min(30,height(EventTable)), :));
end



%% STEP 14: Multi-Signal Overlap of Frequency Events       % [FIX] header added

dataFolder = 'D:\MATLAB CODE\PMU Dataset';

inputFolder = fullfile(dataFolder, 'Step4_Cleaned');
outputFile = fullfile(inputFolder, ...
    'Step14_MultisignalOverlap.csv');

filesToAnalyze = {
    'sigId-6001-PMU_cleaned.csv';
    'sigId-6012-PMU_cleaned.csv'
};

% Frequency must stay FIRST: it is the reference signal below.
signals = {
    'BESS.f';
    'BESS.va_m';
    'BESS.vb_m';
    'BESS.vc_m';
    'BESS.ia_m';
    'BESS.ib_m';
    'BESS.ic_m'
};

threshold = 3.5;

% Merge nearby flagged samples separated by no more than 2 rows.
maxGapRows = 2;

allResults = {};

for k = 1:numel(filesToAnalyze)

    fileName = filesToAnalyze{k};
    filePath = fullfile(inputFolder, fileName);

    if ~isfile(filePath)
        warning('File not found: %s', fileName);
        continue;
    end

    T = readtable(filePath, ...
        'VariableNamingRule', 'preserve');

    timeIdx = find(strcmpi( ...
        T.Properties.VariableNames, 'Time'), 1);

    if isempty(timeIdx)
        warning('Time column missing: %s', fileName);
        continue;
    end

    time = T{:,timeIdx};

    if ~isnumeric(time)
        warning('Time is not numeric: %s', fileName);
        continue;
    end

    time = double(time);

    % Store candidate intervals for each signal.
    signalIntervals = cell(numel(signals),1);

    for j = 1:numel(signals)

        signal = signals{j};
        idx = find(strcmp(T.Properties.VariableNames, signal), 1);

        if isempty(idx)
            signalIntervals{j} = zeros(0,2);
            continue;
        end

        x = T{:,idx};

        if ~isnumeric(x)
            signalIntervals{j} = zeros(0,2);
            continue;
        end

        x = double(x);
        valid = isfinite(time) & isfinite(x);
        validRows = find(valid);
        xv = x(valid);

        if numel(xv) < 2
            signalIntervals{j} = zeros(0,2);
            continue;
        end

        baseline = median(xv);
        deviation = abs(xv - baseline);
        madValue = median(deviation);
        robustSigma = 1.4826 * madValue;

        % [FIX] Same scale rule as Step 11
        if robustSigma > 0
            scale = robustSigma;
        else
            scale = std(xv);
        end

        if scale > 0
            flagged = deviation ./ scale > threshold;
        else
            flagged = false(size(xv));
        end

        rows = validRows(flagged);

        if isempty(rows)
            signalIntervals{j} = zeros(0,2);
            continue;
        end

        % Group adjacent flagged rows.
        groupStart = 1;
        intervals = zeros(0,2);

        for q = 2:(numel(rows)+1)

            if q <= numel(rows) && ...
                    rows(q) - rows(q-1) <= maxGapRows + 1
                continue;
            end

            firstRow = rows(groupStart);
            lastRow = rows(q-1);

            intervals(end+1,:) = ...
                [time(firstRow), time(lastRow)]; %#ok<SAGROW>

            groupStart = q;
        end

        signalIntervals{j} = intervals;
    end

    % Compare each frequency event with voltage/current events.
    fIntervals = signalIntervals{1};

    for e = 1:size(fIntervals,1)

        fStart = fIntervals(e,1);
        fEnd = fIntervals(e,2);

        overlapSignals = {};
        overlapCount = 0;

        for j = 2:numel(signals)

            intervals = signalIntervals{j};
            foundOverlap = false;

            for r = 1:size(intervals,1)
                if intervals(r,1) <= fEnd && ...
                        intervals(r,2) >= fStart
                    foundOverlap = true;
                    break;
                end
            end

            if foundOverlap
                overlapCount = overlapCount + 1;
                overlapSignals{end+1} = signals{j}; %#ok<SAGROW>
            end
        end

        allResults(end+1,:) = { ...
            fileName, fStart, fEnd, ...
            fEnd - fStart, overlapCount, ...
            strjoin(overlapSignals, '; ')}; %#ok<SAGROW>
    end
end

if isempty(allResults)
    warning('No frequency candidate events found.');
else
    R = cell2table(allResults, 'VariableNames', { ...
        'FileName', 'FrequencyEventStart', ...
        'FrequencyEventEnd', 'DurationRecorded', ...
        'OverlappingOtherSignalCount', ...
        'OverlappingSignals'});

    writetable(R, outputFile);

    fprintf('\nSTEP 14 COMPLETED.\n');
    fprintf('Saved to:\n%s\n', outputFile);
    disp(R(1:min(30,height(R)),:));
end



%% STEP 15: Disturbance Window Inspection                  % [FIX] header added

inputFolder = ...
    'D:\MATLAB CODE\PMU Dataset\Step4_Cleaned';

fileName = 'sigId-6001-PMU_cleaned.csv';
filePath = fullfile(inputFolder, fileName);

if ~isfile(filePath)
    error('File not found: %s', filePath);
end

T = readtable(filePath, 'VariableNamingRule', 'preserve');

timeIdx = find(strcmpi(T.Properties.VariableNames, 'Time'), 1);

if isempty(timeIdx)
    error('Time column not found.');
end

time = T{:,timeIdx};

% [FIX] Time must be numeric for the window comparison
if ~isnumeric(time)
    error('Time column must be numeric for Step 15.');
end

time = double(time);

% Focus on the observed disturbance interval.
windowStart = 135;
windowEnd   = 160;
window = time >= windowStart & time <= windowEnd;

if ~any(window)
    warning('No samples between Time %g and %g.', windowStart, windowEnd);
end

signals = {
    'BESS.f';
    'BESS.va_m';
    'BESS.vb_m';
    'BESS.vc_m';
    'BESS.ia_m';
    'BESS.ib_m';
    'BESS.ic_m'
};

figure('Color', 'w', 'Position', [100 50 1100 900]);

plotCount = 0;

for k = 1:numel(signals)

    idx = find(strcmp(T.Properties.VariableNames, signals{k}), 1);

    if isempty(idx)
        continue;
    end

    x = T{:,idx};

    if ~isnumeric(x)
        continue;
    end

    x = double(x);
    valid = window & isfinite(time) & isfinite(x);

    if nnz(valid) < 2
        continue;
    end

    plotCount = plotCount + 1;
    subplot(numel(signals), 1, plotCount);

    plot(time(valid), x(valid), 'b-', 'LineWidth', 0.9);
    grid on;
    ylabel(signals{k}, 'Interpreter', 'none');

    if plotCount == 1
        % [FIX] Plain hyphen instead of en dash (avoids encoding issues)
        title(sprintf('sigId-6001: Disturbance inspection, Time %g-%g', ...
            windowStart, windowEnd));
    end

    if plotCount == numel(signals)
        xlabel('Time (as recorded in CSV)');
    end
end

outFile = fullfile(inputFolder, ...
    'Step15_DisturbanceWindow.png');

safeSave(gcf, outFile);                                % [FIX]
close(gcf);

fprintf('STEP 15 COMPLETED.\n');
fprintf('Plot saved to:\n%s\n', outFile);


%% =====================================================================
%  SECURE DECISION-INTEGRITY FOR SMART-GRID PMU DATA
%  MAIN SCRIPT  -  PART 2 (STEPS 16-23)
%  Method: physics + robust statistics | NO AI / ML / DL
%
%  Main corrections in this part:
%   * STEP 17 : event gaps merged, real recovery definition
%   * STEP 19 : re-uses Step-16 flags (no inconsistent recomputation)
%   * STEP 21 : rng actually used (random positions/signs/replay lag),
%               attacks on different signal groups, attack-free
%               calibration segment, attack event table saved
%   * STEP 22 : ORACLE-FREE detector (no clean counterpart, no known
%               replay lag, causal baseline, thresholds from an
%               attack-free calibration segment, cross-PMU / ROCOF /
%               unbalance / replay physics checks, physical-event vs
%               cyber-concern discrimination), compared with the old
%               Step-16 rule; event-level delay and false alarms/hour
%   * STEP 22 diagnostics: hard-coded row ranges removed
%   * STEP 22O: tautological controller/estimator REPLACED by a
%               decision-integrity layer (clean vs attacked vs secured
%               operational decisions)
%   * [UPDATE v2] STEP 22: cross-PMU VOLTAGE consistency check added;
%               STEP 22O: secured voltage rebuilt from peer buses
%   * STEP 23 : reads CSV outputs only (no workspace dependence),
%               decision-integrity and three-layer summary from real
%               metrics
%  NOTE: Steps 16-23 are a single-file development stage. Report the
%  held-out results of Part 3 (Steps 24-33) in the paper.
%  Changes are marked with  % [FIX]  or  % [ADDED]
% =====================================================================


%% =========================================================
% STEP 16: RULE-BASED PMU DECISION INTEGRITY CHECK
% Method: Statistical rules; NO AI / ML / DL
% Note: global (non-causal) median/MAD on one file. This rule is kept
% as the BASELINE method that the Step-22 detector is compared to.
% =========================================================

disp(' ');
disp('=========================================================');
disp(' STEP 16: PMU DECISION INTEGRITY CHECK (BASELINE RULE)');
disp('=========================================================');

% Use the cleaned dataset created by Step 8
inputFolder = ...
    'D:\MATLAB CODE\PMU Dataset\Step4_Cleaned';

fileName = 'sigId-6001-PMU_cleaned.csv';
filePath = fullfile(inputFolder, fileName);

if ~isfile(filePath)
    error('Cleaned file not found: %s', filePath);
end

T = readtable(filePath, 'VariableNamingRule', 'preserve');

% Locate Time column
timeIdx = find(strcmpi(T.Properties.VariableNames, 'Time'), 1);

if isempty(timeIdx)
    error('Time column not found in cleaned dataset.');
end

time = T{:, timeIdx};

if ~isnumeric(time)
    error('Time column must be numeric for this check.');
end

time = double(time(:));
n = height(T);

% Signals selected for this initial integrity check
signals = {
    'BESS.f'
    'BESS.va_m'
    'BESS.vb_m'
    'BESS.vc_m'
    'BESS.ia_m'
    'BESS.ib_m'
    'BESS.ic_m'
};

% Robust anomaly threshold
% This is a candidate threshold, not a validated attack threshold.
zThreshold = 3.5;

signalFlags = false(n, numel(signals));
signalAvailable = false(n, numel(signals));

for k = 1:numel(signals)

    idx = find(strcmp(T.Properties.VariableNames, signals{k}), 1);

    if isempty(idx)
        fprintf('Signal not found; skipped: %s\n', signals{k});
        continue;
    end

    x = T{:, idx};

    if ~isnumeric(x)
        fprintf('Non-numeric signal; skipped: %s\n', signals{k});
        continue;
    end

    x = double(x(:));
    valid = isfinite(x) & isfinite(time);

    signalAvailable(:, k) = valid;

    if nnz(valid) < 10
        fprintf('Insufficient valid samples; skipped: %s\n', ...
            signals{k});
        continue;
    end

    % Median and MAD estimated from available samples
    xValid = x(valid);
    medX = median(xValid);
    madX = median(abs(xValid - medX));

    if madX > 0
        robustZ = 0.6745 .* (x - medX) ./ madX;
        signalFlags(valid, k) = ...
            abs(robustZ(valid)) > zThreshold;
    else
        % Fallback if MAD is zero
        stdX = std(xValid);

        if stdX > 0
            zFallback = (x - medX) ./ stdX;
            signalFlags(valid, k) = ...
                abs(zFallback(valid)) > zThreshold;
        else
            % Constant signal: do not flag it using this rule
            signalFlags(:, k) = false;
        end
    end
end

% Count anomalous signals and available signals at each timestamp
AnomalySignalCount = sum(signalFlags, 2);
AvailableSignalCount = sum(signalAvailable, 2);

% Decision rules
IntegrityDecision = strings(n, 1);

for r = 1:n

    if ~isfinite(time(r))
        IntegrityDecision(r) = "Invalid_Time";

    elseif AvailableSignalCount(r) < 2
        IntegrityDecision(r) = "Insufficient_Data";

    elseif AnomalySignalCount(r) >= 2
        IntegrityDecision(r) = "Integrity_Concern";

    elseif AnomalySignalCount(r) == 1
        IntegrityDecision(r) = "Single_Signal_Anomaly";

    else
        IntegrityDecision(r) = "No_Rule_Triggered";
    end
end

% Preserve the original time sequence and missing values
IntegrityTable = table( ...
    time, AvailableSignalCount, AnomalySignalCount, ...
    IntegrityDecision, ...
    'VariableNames', { ...
    'Time', 'AvailableSignalCount', ...
    'AnomalySignalCount', 'IntegrityDecision'});

% Add one flag column for each selected signal (re-used in Step 19)
for k = 1:numel(signals)
    safeName = matlab.lang.makeValidName(signals{k});
    IntegrityTable.(safeName) = signalFlags(:, k);
end

% Save results
outFile = fullfile(inputFolder, ...
    'Step16_DecisionIntegrity_sigId6001.csv');

writetable(IntegrityTable, outFile);

% Report counts
fprintf('\n--- STEP 16 DECISION SUMMARY ---\n');
disp(groupsummary(IntegrityTable, 'IntegrityDecision'));

fprintf('\nResults saved to:\n%s\n', outFile);
fprintf('\nSTEP 16 COMPLETED.\n');


%% =========================================================
% STEP 17: INTEGRITY EVENT DURATION AND RECOVERY ANALYSIS
% Method: Rule-based; NO AI / ML / DL
% [FIX] (1) Concern runs separated by <= maxGapRows rows are merged
%           (same rule as Step 13), so one disturbance is not split
%           into many tiny events.
%       (2) Old recovery check was always "Concern_Ended_Next_Sample"
%           by construction. Recovery now means: recoveryHold
%           consecutive "No_Rule_Triggered" samples after the event.
% =========================================================

disp(' ');
disp('=========================================================');
disp(' STEP 17: INTEGRITY EVENT DURATION AND RECOVERY');
disp('=========================================================');

inputFolder = ...
    'D:\MATLAB CODE\PMU Dataset\Step4_Cleaned';

inputFile = fullfile(inputFolder, ...
    'Step16_DecisionIntegrity_sigId6001.csv');

if ~isfile(inputFile)
    error('STEP 16 output file not found: %s', inputFile);
end

T17 = readtable(inputFile, 'VariableNamingRule', 'preserve');

% Read time and decision columns
time = double(T17.Time(:));
decision = string(T17.IntegrityDecision(:));
n17 = numel(decision);

if numel(time) ~= n17
    error('Time and decision lengths do not match.');
end

maxGapRows   = 2;   % [ADDED] merge runs separated by <= 2 rows
recoveryHold = 5;   % [ADDED] recovery = 5 consecutive quiet samples

% Identify integrity concern samples
isConcern = decision == "Integrity_Concern";

runStart = find(isConcern & [true; ~isConcern(1:end-1)]);
runEnd   = find(isConcern & [~isConcern(2:end); true]);

% [ADDED] Merge nearby runs
startRows = zeros(0,1);
endRows   = zeros(0,1);

if ~isempty(runStart)
    mS = runStart(1);
    mE = runEnd(1);

    for k = 2:numel(runStart)
        if runStart(k) - mE - 1 <= maxGapRows
            mE = runEnd(k);
        else
            startRows(end+1,1) = mS; %#ok<SAGROW>
            endRows(end+1,1)   = mE; %#ok<SAGROW>
            mS = runStart(k);
            mE = runEnd(k);
        end
    end

    startRows(end+1,1) = mS;
    endRows(end+1,1)   = mE;
end

numEvents = numel(startRows);

EventID = (1:numEvents)';
StartRow = startRows;
EndRow = endRows;

StartTime = time(startRows);
EndTime = time(endRows);

SampleCount = EndRow - StartRow + 1;
DurationTimeUnits = EndTime - StartTime;

ConcernSamples = zeros(numEvents, 1);
for k = 1:numEvents
    ConcernSamples(k) = sum(isConcern(StartRow(k):EndRow(k)));
end

% [FIX] Recovery: first row after the event from which the next
%       recoveryHold samples are all "No_Rule_Triggered"
isQuiet = decision == "No_Rule_Triggered";
quietStart = movsum(double(isQuiet), [0 recoveryHold-1]) >= recoveryHold;

RecoveryRow = nan(numEvents, 1);
RecoveryTime = nan(numEvents, 1);
RecoverySamples = nan(numEvents, 1);
RecoveryStatus = strings(numEvents, 1);

for k = 1:numEvents

    if k < numEvents
        searchEnd = StartRow(k+1) - 1;
    else
        searchEnd = n17;
    end

    firstSearch = EndRow(k) + 1;
    rIdx = [];

    if firstSearch <= searchEnd
        rIdx = find(quietStart(firstSearch:searchEnd), 1);
    end

    if ~isempty(rIdx)
        RecoveryRow(k) = firstSearch + rIdx - 1;
        RecoveryTime(k) = time(RecoveryRow(k));
        RecoverySamples(k) = RecoveryRow(k) - EndRow(k);
        RecoveryStatus(k) = "Recovered";
    elseif searchEnd == n17
        RecoveryStatus(k) = "End_Of_Dataset";
    else
        RecoveryStatus(k) = "Not_Recovered_Before_Next_Event";
    end
end

% Create event summary table
EventTable = table( ...
    EventID, StartRow, EndRow, ...
    StartTime, EndTime, SampleCount, ConcernSamples, ...
    DurationTimeUnits, RecoveryRow, ...
    RecoveryTime, RecoverySamples, RecoveryStatus);

% Save event summary
outFile = fullfile(inputFolder, ...
    'Step17_IntegrityEventSummary_sigId6001.csv');

writetable(EventTable, outFile);

fprintf('\nTotal integrity concern samples: %d\n', sum(isConcern));
fprintf('Raw concern runs: %d | Events after merging: %d\n', ...
    numel(runStart), numEvents);

if numEvents > 0
    fprintf('Recovered events: %d of %d\n', ...
        sum(RecoveryStatus == "Recovered"), numEvents);
end

fprintf('\nFirst 20 events:\n');
disp(EventTable(1:min(20, height(EventTable)), :));

fprintf('\nEvent summary saved to:\n%s\n', outFile);
fprintf('\nSTEP 17 COMPLETED.\n');


%% =========================================================
% STEP 18: INTEGRITY EVENT VALIDATION
% Rule-based screening; NO AI / ML / DL
% =========================================================

disp(' ');
disp('=========================================================');
disp(' STEP 18: INTEGRITY EVENT VALIDATION');
disp('=========================================================');

inputFolder = ...
    'D:\MATLAB CODE\PMU Dataset\Step4_Cleaned';

decisionFile = fullfile(inputFolder, ...
    'Step16_DecisionIntegrity_sigId6001.csv');

eventFile = fullfile(inputFolder, ...
    'Step17_IntegrityEventSummary_sigId6001.csv');

if ~isfile(decisionFile)
    error('STEP 16 output not found: %s', decisionFile);
end

if ~isfile(eventFile)
    error('STEP 17 output not found: %s', eventFile);
end

D = readtable(decisionFile, 'VariableNamingRule', 'preserve');
E = readtable(eventFile, 'VariableNamingRule', 'preserve');

% Initialize event-level measurements
nEvents = height(E);

PeakAnomalySignalCount = zeros(nEvents, 1);
MeanAnomalySignalCount = zeros(nEvents, 1);
MultiSignalSupportPercent = zeros(nEvents, 1);
EventScreening = strings(nEvents, 1);

for k = 1:nEvents

    firstRow = E.StartRow(k);
    lastRow  = E.EndRow(k);

    if firstRow < 1 || lastRow > height(D) || firstRow > lastRow
        error('Invalid row boundaries for event %d.', k);
    end

    % Anomaly signal counts during this event
    counts = D.AnomalySignalCount(firstRow:lastRow);

    PeakAnomalySignalCount(k) = max(counts);
    MeanAnomalySignalCount(k) = mean(counts);

    % Percentage of event samples supported by 2+ signals
    MultiSignalSupportPercent(k) = ...
        100 * mean(counts >= 2);

    % Screening rules; not ground-truth attack labels
    if E.SampleCount(k) >= 3 && ...
            MultiSignalSupportPercent(k) >= 80

        EventScreening(k) = "Persistent_Multisignal_Candidate";

    elseif E.SampleCount(k) >= 3

        EventScreening(k) = "Persistent_Event_Review";

    elseif MultiSignalSupportPercent(k) > 0

        EventScreening(k) = "Brief_Multisignal_Candidate";

    else

        EventScreening(k) = "Brief_Event_Review";
    end
end

% Add screening results to event table
E.PeakAnomalySignalCount = PeakAnomalySignalCount;
E.MeanAnomalySignalCount = MeanAnomalySignalCount;
E.MultiSignalSupportPercent = MultiSignalSupportPercent;
E.EventScreening = EventScreening;

% Save validated screening table
outFile = fullfile(inputFolder, ...
    'Step18_IntegrityEventValidation_sigId6001.csv');

writetable(E, outFile);

fprintf('\n--- STEP 18 SCREENING SUMMARY ---\n');

if nEvents > 0
    disp(groupsummary(E, 'EventScreening'));

    fprintf('\nFirst 20 screened events:\n');
    disp(E(1:min(20, height(E)), ...
        {'EventID', 'SampleCount', ...
         'DurationTimeUnits', 'PeakAnomalySignalCount', ...
         'MultiSignalSupportPercent', 'EventScreening'}));
else
    disp('No integrity events to screen.');
end

fprintf('\nResults saved to:\n%s\n', outFile);
fprintf('\nSTEP 18 COMPLETED.\n');


%% =========================================================
% STEP 19: SIGNAL-WISE INTEGRITY EVENT EVIDENCE
% No AI / ML / DL
% [FIX] Re-uses the per-signal flags saved by Step 16 instead of
%       recomputing them with a different fallback rule. Old version
%       could report "events without signal flags" for the same
%       samples that Step 16 had flagged.
% =========================================================

fprintf('\n=========================================================\n');
fprintf(' STEP 19: SIGNAL-WISE EVENT EVIDENCE\n');
fprintf('=========================================================\n');

baseFolder = 'D:\MATLAB CODE\PMU Dataset\Step4_Cleaned';

decisionFile = fullfile(baseFolder, ...
    'Step16_DecisionIntegrity_sigId6001.csv');
eventFile = fullfile(baseFolder, ...
    'Step17_IntegrityEventSummary_sigId6001.csv');

assert(isfile(decisionFile), 'Step 16 file missing.');
assert(isfile(eventFile), 'Step 17 file missing.');

D = readtable(decisionFile, 'VariableNamingRule', 'preserve');
E = readtable(eventFile, 'VariableNamingRule', 'preserve');

signalNames = {'BESS.f','BESS.va_m','BESS.vb_m', ...
    'BESS.vc_m','BESS.ia_m','BESS.ib_m','BESS.ic_m'};

n = height(D);
m = numel(signalNames);
SignalFlag = false(n, m);
found = false(1, m);

for j = 1:m
    flagCol = matlab.lang.makeValidName(signalNames{j});   % e.g. BESS_f

    if ismember(flagCol, D.Properties.VariableNames)
        SignalFlag(:, j) = logical(double(D.(flagCol)));
        found(j) = true;
        fprintf('FOUND: %s (column %s)\n', signalNames{j}, flagCol);
    else
        fprintf('NOT FOUND in Step-16 output: %s\n', signalNames{j});
    end
end

if ~any(found)
    error('No Step-16 signal flag columns found.');
end

if height(E) > 0 && (any(E.StartRow < 1) || any(E.EndRow > n) || ...
        any(E.StartRow > E.EndRow))
    error('Step 17 event row indices are invalid.');
end

numEvents = height(E);

EventID = zeros(numEvents,1);
StartRow = zeros(numEvents,1);
EndRow = zeros(numEvents,1);
SampleCount = zeros(numEvents,1);
FlaggedSignalCount = zeros(numEvents,1);
SignalsWithFlags = strings(numEvents,1);
MostFrequentFlaggedSignal = strings(numEvents,1);

for k = 1:numEvents
    r1 = E.StartRow(k);
    r2 = E.EndRow(k);

    flags = SignalFlag(r1:r2, :);
    signalSampleCounts = sum(flags, 1);
    involved = signalSampleCounts > 0;

    EventID(k) = E.EventID(k);
    StartRow(k) = r1;
    EndRow(k) = r2;
    SampleCount(k) = r2 - r1 + 1;
    FlaggedSignalCount(k) = sum(involved);

    if any(involved)
        SignalsWithFlags(k) = strjoin( ...
            string(signalNames(involved)), ', ');
        [~, bestIdx] = max(signalSampleCounts);
        MostFrequentFlaggedSignal(k) = string(signalNames{bestIdx});
    else
        SignalsWithFlags(k) = "None";
        MostFrequentFlaggedSignal(k) = "None";
    end
end

Evidence = table(EventID, StartRow, EndRow, SampleCount, ...
    FlaggedSignalCount, SignalsWithFlags, ...
    MostFrequentFlaggedSignal);

outFile = fullfile(baseFolder, ...
    'Step19_SignalWiseEventEvidence_sigId6001.csv');

writetable(Evidence, outFile);

fprintf('\n--- STEP 19 SUMMARY ---\n');
fprintf('Total events: %d\n', numEvents);
fprintf('Events with signal flags: %d\n', sum(FlaggedSignalCount > 0));
fprintf('Events without signal flags: %d\n', sum(FlaggedSignalCount == 0));

fprintf('\nFirst 20 events:\n');
disp(Evidence(1:min(20, height(Evidence)), :));

fprintf('\nSaved to:\n%s\n', outFile);
fprintf('\nSTEP 19 COMPLETED.\n');


%% =========================================================
% STEP 20: DECISION INTEGRITY DESCRIPTIVE SUMMARY (REAL DATA)
% Rule-based - NO AI / ML / DL
% Note: these are descriptive percentages on real data (no labels);
%       they are NOT detection accuracy.
% =========================================================
fprintf('\n=========================================================\n');
fprintf(' STEP 20: DECISION INTEGRITY DESCRIPTIVE SUMMARY\n');
fprintf('=========================================================\n');

baseFolder = 'D:\MATLAB CODE\PMU Dataset\Step4_Cleaned';

decisionFile = fullfile(baseFolder, ...
    'Step16_DecisionIntegrity_sigId6001.csv');
eventFile = fullfile(baseFolder, ...
    'Step17_IntegrityEventSummary_sigId6001.csv');
evidenceFile = fullfile(baseFolder, ...
    'Step19_SignalWiseEventEvidence_sigId6001.csv');

assert(isfile(decisionFile), 'STEP 16 output file missing.');
assert(isfile(eventFile), 'STEP 17 output file missing.');
assert(isfile(evidenceFile), 'STEP 19 output file missing.');

D = readtable(decisionFile, 'VariableNamingRule', 'preserve');
E = readtable(eventFile, 'VariableNamingRule', 'preserve');
S = readtable(evidenceFile, 'VariableNamingRule', 'preserve');

% Sample-level decision counts
decision = string(D.IntegrityDecision);
totalSamples = numel(decision);

recognizedDecision = ...
    decision == "Integrity_Concern" | ...
    decision == "Single_Signal_Anomaly" | ...
    decision == "No_Rule_Triggered" | ...
    decision == "Insufficient_Data" | ...
    decision == "Invalid_Time";

if any(~recognizedDecision)
    warning('Some samples have unrecognized decision categories.');
end

fprintf('Recognized decision samples: %d of %d\n', ...
    sum(recognizedDecision), totalSamples);

concernCount = sum(decision == "Integrity_Concern");
singleCount  = sum(decision == "Single_Signal_Anomaly");
normalRuleCount = sum(decision == "No_Rule_Triggered");
insufficientCount = sum(decision == "Insufficient_Data");
invalidTimeCount = sum(decision == "Invalid_Time");        % [ADDED]

ConcernPercent = 100 * concernCount / max(totalSamples,1);
SingleAnomalyPercent = 100 * singleCount / max(totalSamples,1);
NoRuleTriggeredPercent = 100 * normalRuleCount / max(totalSamples,1);
InsufficientDataPercent = 100 * insufficientCount / max(totalSamples,1);

% Event-level descriptive measures
totalEvents = height(E);
if totalEvents > 0
    MeanEventSamples = mean(E.SampleCount);
    MaxEventSamples = max(E.SampleCount);
    PersistentByDurationCount = sum(E.SampleCount >= 3);
    RecoveredEvents = sum(string(E.RecoveryStatus) == "Recovered"); % [ADDED]
else
    MeanEventSamples = 0;
    MaxEventSamples = 0;
    PersistentByDurationCount = 0;
    RecoveredEvents = 0;
end

eventsWithSignalEvidence = sum(S.FlaggedSignalCount > 0);
eventsWithoutSignalEvidence = sum(S.FlaggedSignalCount == 0);

Metric = [
    "TotalSamples"
    "IntegrityConcernSamples"
    "SingleSignalAnomalySamples"
    "NoRuleTriggeredSamples"
    "InsufficientDataSamples"
    "InvalidTimeSamples"
    "IntegrityConcernPercent"
    "SingleSignalAnomalyPercent"
    "NoRuleTriggeredPercent"
    "InsufficientDataPercent"
    "TotalIntegrityEvents"
    "MeanEventSamples"
    "MaximumEventSamples"
    "EventsAtLeast3Samples"
    "RecoveredEvents"
    "EventsWithSignalEvidence"
    "EventsWithoutSignalEvidence"
];

Value = [
    totalSamples
    concernCount
    singleCount
    normalRuleCount
    insufficientCount
    invalidTimeCount
    ConcernPercent
    SingleAnomalyPercent
    NoRuleTriggeredPercent
    InsufficientDataPercent
    totalEvents
    MeanEventSamples
    MaxEventSamples
    PersistentByDurationCount
    RecoveredEvents
    eventsWithSignalEvidence
    eventsWithoutSignalEvidence
];

Step20Summary = table(Metric, Value);

outFile = fullfile(baseFolder, ...
    'Step20_DecisionIntegrityPerformance_sigId6001.csv');
writetable(Step20Summary, outFile);

fprintf('\n--- STEP 20 SUMMARY ---\n');
disp(Step20Summary);
fprintf('\nSaved to:\n%s\n', outFile);
fprintf('\nSTEP 20 COMPLETED.\n');


%% ============================================================
% STEP-21: SYNTHETIC CYBERATTACK DATA GENERATION
% Purpose: Create controlled attack scenarios with known labels
% Method: Rule-based statistical signal perturbation
% AI / ML / DL: NOT USED | Original PMU data: NOT MODIFIED
%
% [FIX] rng is now really used: random window positions, random bias
%       sign and a random (UNKNOWN to the detector) replay lag.
% [FIX] Attacks target different signal groups (all / voltage /
%       current / frequency only) instead of always all 7 signals.
% [ADDED] Rows 1..calibRows are kept attack-free: Step 22 calibrates
%       its thresholds there (commissioning period).
% [ADDED] Attack event table saved separately (evaluation only).
% ============================================================

rng(21, 'twister');

%% STEP 21.1: FILE PATHS

baseFolder = 'D:\MATLAB CODE\PMU Dataset\Step4_Cleaned';

inputFile = fullfile(baseFolder, ...
    'sigId-6001-PMU_cleaned.csv');

attackedFile = fullfile(baseFolder, ...
    'Step21_SyntheticAttacked_sigId6001.csv');

groundTruthFile = fullfile(baseFolder, ...
    'Step21_GroundTruth_sigId6001.csv');

eventsFile = fullfile(baseFolder, ...
    'Step21_AttackEvents_sigId6001.csv');                  % [ADDED]

if ~isfile(inputFile)
    error('Cleaned input file not found: %s', inputFile);
end

%% STEP 21.2: SETTINGS

L = 200;                    % attack window length (rows)
W = 1200;                   % guard after each attack (= Step-22 baseline length)
calibRows = 3000;           % attack-free calibration rows (must match Step 22)
replayLagRange = [300 3000];% replay lag drawn at random (rows)
replayNoiseFrac = 0.1;      % replay noise, in local-noise units

%% STEP 21.3: LOAD ORIGINAL CLEANED DATA

T = readtable(inputFile, ...
    'VariableNamingRule', 'preserve');

OriginalT = T;  % Keep an untouched copy

n = height(T);

fprintf('\nSTEP 21: SYNTHETIC ATTACK GENERATION\n');
fprintf('Input samples: %d\n', n);

%% STEP 21.4: SELECT AVAILABLE BESS SIGNALS

candidateSignals = { ...
    'BESS.f', ...
    'BESS.va_m', 'BESS.vb_m', 'BESS.vc_m', ...
    'BESS.ia_m', 'BESS.ib_m', 'BESS.ic_m'};

signalNames = candidateSignals( ...
    ismember(candidateSignals, T.Properties.VariableNames));

if isempty(signalNames)
    error('None of the selected BESS signals were found.');
end

nS = numel(signalNames);
X = nan(n, nS);

for j = 1:nS
    v = T.(signalNames{j});

    if isnumeric(v) || islogical(v)
        X(:,j) = double(v);
    else
        X(:,j) = str2double(string(v));
    end
end

idxF = find(strcmp(signalNames, 'BESS.f'));
idxV = find(ismember(signalNames, {'BESS.va_m','BESS.vb_m','BESS.vc_m'}));
idxI = find(ismember(signalNames, {'BESS.ia_m','BESS.ib_m','BESS.ic_m'}));

fprintf('Selected signals: %d\n', nS);
disp(signalNames(:));

%% STEP 21.5: ESTIMATE SIGNAL SCALES FROM CLEAN DATA

% Global robust scale: sizes the attack magnitude
signalScale = nan(1, nS);

for j = 1:nS

    x = X(:,j);
    x = x(isfinite(x));

    if numel(x) < 20
        warning('Too few valid samples for %s. Signal skipped.', ...
            signalNames{j});
        continue;
    end

    medx = median(x);
    s = 1.4826 * median(abs(x - medx));

    if ~isfinite(s) || s <= eps(max(1,abs(medx)))
        s = std(x);
    end

    if isfinite(s) && s > eps(max(1,abs(medx)))
        signalScale(j) = s;
    else
        warning('Cannot estimate usable scale for %s.', signalNames{j});
    end
end

usableSignals = isfinite(signalScale) & signalScale > 0;

if ~any(usableSignals)
    error('No selected signal has a usable scale.');
end

% [ADDED] Local noise scale (residual around causal median, calibration
%         rows only) - used only to add realistic noise to the replay
localScale = zeros(1, nS);

for j = 1:nS
    res = X(:,j) - movmedian(X(:,j), [W 0], 'omitnan');
    v = res(1:min(calibRows, n));
    v = v(isfinite(v));

    if numel(v) >= 10
        s = 1.4826 * median(abs(v - median(v)));
        if ~(s > 0), s = std(v); end
        if isfinite(s), localScale(j) = s; end
    end
end

%% STEP 21.6: INITIALIZE GROUND-TRUTH LABELS

% AttackType codes:
% 0 = Normal
% 1 = FDIA-like additive bias (all signals)
% 2 = Gradual bias (voltage signals)
% 3 = Replay-like (all signals, unknown lag)
% 4 = Burst disturbance (current signals)
% 5 = Frequency-only FDIA (single signal)

AttackLabel = zeros(n,1);
AttackType  = zeros(n,1);
AttackID    = zeros(n,1);
AttackTypeName = repmat("Normal", n, 1);

types = ["FDIA_like", "Gradual_Bias", "Replay_like", "Burst", "FreqOnly_FDIA"];
nA = numel(types);

startMin = max(calibRows, replayLagRange(2)) + 1;
availLen = n - startMin + 1;
slot = floor(availLen / nA);

if slot < L + W
    error('Dataset too short: need about %d rows, have %d.', ...
        startMin + nA*(L+W), n);
end

typeOrder = randperm(nA);   % random order of attack types
X0 = X;                     % clean copy (replay source)
ev = cell(nA, 7);

%% STEP 21.7: INJECT ATTACKS (random non-overlapping windows)

usableIdx = find(usableSignals);

for k = 1:nA

    code = typeOrder(k);
    ty = types(code);

    slotStart = startMin + (k-1)*slot;
    s = slotStart + randi(slot - L - W + 1) - 1;
    idx = (s:s+L-1)';

    sg = 2*(rand > 0.5) - 1;    % random bias sign
    lag = NaN;

    switch ty

        case "FDIA_like"
            % Constant additive bias of 5 scale units on all signals
            tgt = usableIdx; mag = 5; targetName = "All";
            for j = tgt
                X(idx,j) = X(idx,j) + sg*mag*signalScale(j);
            end

        case "Gradual_Bias"
            % Bias ramps from 0 to 4 scale units on voltage signals
            tgt = intersect(idxV, usableIdx); mag = 4; targetName = "Voltage";
            ramp = linspace(0, mag, L)';
            for j = tgt
                X(idx,j) = X(idx,j) + sg*ramp*signalScale(j);
            end

        case "Replay_like"
            % Earlier clean segment replayed with a RANDOM lag
            tgt = usableIdx; mag = 0; targetName = "All";
            lag = randi(replayLagRange);
            for j = tgt
                X(idx,j) = X0(idx-lag, j) + ...
                    replayNoiseFrac * localScale(j) * randn(L,1);
            end

        case "Burst"
            % Oscillatory burst of 5 scale units on current signals
            tgt = intersect(idxI, usableIdx); mag = 5; targetName = "Current";
            burst = sin(2*pi*(0:L-1)'/20);
            for j = tgt
                X(idx,j) = X(idx,j) + mag*signalScale(j)*burst;
            end

        case "FreqOnly_FDIA"
            % 3 scale units on frequency only (single-signal attack)
            tgt = intersect(idxF, usableIdx); mag = 3; targetName = "Frequency";
            for j = tgt
                X(idx,j) = X(idx,j) + sg*mag*signalScale(j);
            end
    end

    AttackLabel(idx) = 1;
    AttackType(idx) = code;
    AttackID(idx) = k;
    AttackTypeName(idx) = ty;

    ev(k,:) = {k, ty, targetName, s, s+L-1, mag, lag};
end

%% STEP 21.8: BUILD ATTACKED DATA TABLE

AttackedT = OriginalT;

for j = 1:nS
    AttackedT.(signalNames{j}) = X(:,j);
end

% Ground-truth labels are kept in SEPARATE files so they do not
% accidentally become detector inputs.
GroundTruth = table( ...
    (1:n)', AttackLabel, AttackType, AttackTypeName, AttackID, ...
    'VariableNames', { ...
    'SampleRow', 'AttackLabel', 'AttackType', 'AttackTypeName', 'AttackID'});

AttackEvents = cell2table(ev, 'VariableNames', ...
    {'EventID','Type','Target','StartRow','EndRow','Magnitude','ReplayLag'});
AttackEvents.Type = string(AttackEvents.Type);
AttackEvents.Target = string(AttackEvents.Target);
AttackEvents = sortrows(AttackEvents, 'StartRow');

%% STEP 21.9: SAVE OUTPUTS

writetable(AttackedT, attackedFile);
writetable(GroundTruth, groundTruthFile);
writetable(AttackEvents, eventsFile);

%% STEP 21.10: VERIFY OUTPUTS

fprintf('\n========== STEP 21 SUMMARY ==========\n');
fprintf('Original samples: %d\n', n);
fprintf('Attack-free calibration rows: 1-%d\n', calibRows);
fprintf('Attack window length: %d rows\n', L);
fprintf('Synthetic attack samples: %d\n', sum(AttackLabel == 1));
fprintf('Normal-labelled samples: %d\n', sum(AttackLabel == 0));

disp('Attack events (evaluation only):');
disp(AttackEvents);

fprintf('\nAttacked dataset saved:\n%s\n', attackedFile);
fprintf('Ground truth saved:\n%s\n', groundTruthFile);
fprintf('Attack events saved:\n%s\n', eventsFile);

fprintf('\nIMPORTANT:\n');
fprintf(['These labels describe injected synthetic scenarios only. ' ...
    'They are not real attack labels.\n']);
fprintf('Do not use ground-truth files as detector inputs.\n');
fprintf('\nSTEP 21 COMPLETED.\n');


%% ============================================================
% STEP-22: ORACLE-FREE DECISION-INTEGRITY DETECTION + VALIDATION
% Physics/statistics-based; NO AI / ML / DL
%
% [FIX] The old detector compared every attacked row with the SAME
%       row of the clean file (Xbase) and searched replay only at the
%       known lag 201. Both are impossible in a real grid (oracle).
%       The detector below uses ONLY the attacked measurements:
%   (1) causal robust residual (rolling median of PAST W samples)
%   (2) cross-PMU frequency consistency (BESS vs Hydro PMUs)
%   (3) ROCOF physical-limit check
%   (4) three-phase voltage-unbalance consistency
%   (5) replay search over ALL lags in [replayLagMin, replayLagMax]
%   (6) peer disturbance -> "Physical_Event" vs "Cyber concern"
%   Thresholds come from the attack-free calibration rows only.
%   Ground truth is read only AFTER detection, for evaluation.
% ============================================================

disp(' ');
disp('============================================================');
disp(' STEP-22: ORACLE-FREE DETECTION AND VALIDATION');
disp('============================================================');

%% 22.1 FILE PATHS
baseFolder = ...
    'D:\MATLAB CODE\PMU Dataset\Step4_Cleaned';

attackedFile = fullfile(baseFolder, ...
    'Step21_SyntheticAttacked_sigId6001.csv');
groundTruthFile = fullfile(baseFolder, ...
    'Step21_GroundTruth_sigId6001.csv');
eventsFile = fullfile(baseFolder, ...
    'Step21_AttackEvents_sigId6001.csv');

assert(isfile(attackedFile), 'Attacked dataset not found. Run Step 21.');
assert(isfile(groundTruthFile), 'Ground-truth file not found. Run Step 21.');
assert(isfile(eventsFile), 'Attack events file not found. Run Step 21.');

%% 22.2 DETECTOR SETTINGS
signalNames = {'BESS.f','BESS.va_m','BESS.vb_m','BESS.vc_m', ...
               'BESS.ia_m','BESS.ib_m','BESS.ic_m'};
peerFreqNames = {'Hydro2Unit1.f','Hydro2Unit2.f','Hydro1_Diesel_Line.f'};
peerVoltNames = {'Hydro1_Diesel_Line.va_m','Hydro1_Diesel_Line.vb_m', ...
                 'Hydro1_Diesel_Line.vc_m','Hydro2Unit1.va_m', ...
                 'Hydro2Unit1.vc_m','Hydro2Unit2.va_m','Hydro2Unit2.vc_m'};

calibRows    = 3000;   % attack-free rows (must match Step 21)
W            = 1200;   % causal baseline length (rows)
Wcross       = 6000;   % causal window for cross-PMU offset (rows)
calibQuant   = 99.9;   % threshold percentile on calibration rows
zMin         = 4;      % minimum robust-z threshold
rocofQuant   = 99.95;
rocofFactor  = 1.2;
minFlagged   = 2;      % statistical rule: >= 2 signals
persistK     = 3;      % concern if >= K raw flags ...
persistM     = 5;      % ... in the last M rows (causal)

replaySignals = {'BESS.f','BESS.va_m','BESS.ia_m'};
replayM       = 20;    % matching window (rows)
replayLagMin  = 50;    % replay lag is UNKNOWN: whole range searched
replayLagMax  = 3000;
replayTol     = 0.5;   % match tolerance (local-noise units)
replayMinAct  = 0.5;   % window must show real variation

eventTolAfter = 50;    % rows allowed after attack end for detection

madScale = @(v) 1.4826 * median(abs(v - median(v)));
pctl = @(v, p) interp1(linspace(0, 100, numel(v)), sort(v(:)), p);
persistFn = @(x) movsum(double(x(:)), [persistM-1 0]) >= persistK;

%% 22.3 LOAD ATTACKED MEASUREMENTS (detector input)
AttackedData = readtable(attackedFile, 'VariableNamingRule', 'preserve');
N = height(AttackedData);
vars = AttackedData.Properties.VariableNames;

assert(calibRows < N, 'calibRows must be smaller than the dataset length.');

timeIdx = find(strcmpi(vars, 'Time'), 1);
Ts = 1;
if ~isempty(timeIdx) && isnumeric(AttackedData{:, timeIdx})
    dt = diff(double(AttackedData{:, timeIdx}));
    dt = dt(isfinite(dt) & dt > 0);
    if ~isempty(dt), Ts = median(dt); end
else
    warning('Time not usable; Ts = 1 assumed.');
end
fprintf('Total samples: %d | Ts = %.6g time units\n', N, Ts);

nS = numel(signalNames);
X = nan(N, nS);
for j = 1:nS
    assert(ismember(signalNames{j}, vars), 'Signal %s missing.', signalNames{j});
    X(:,j) = double(AttackedData.(signalNames{j}));
end

idxF = find(strcmp(signalNames, 'BESS.f'));
idxV = find(ismember(signalNames, {'BESS.va_m','BESS.vb_m','BESS.vc_m'}));
replayIdx = find(ismember(signalNames, replaySignals));

% Peers with >= 50% valid data in the calibration rows
% [FIX] Offline units are also excluded: a frequency peer must be
%       within 1 Hz of BESS frequency, a voltage peer must be above
%       50 % of the BESS voltage level (e.g. Hydro2Unit2 ~ 4e-5 pu).
refF = median(X(1:calibRows, idxF), 'omitnan');
refV = median(reshape(X(1:calibRows, idxV), [], 1), 'omitnan');

peerFreqUsed = {};
for p = 1:numel(peerFreqNames)
    if ismember(peerFreqNames{p}, vars)
        x = double(AttackedData.(peerFreqNames{p}));
        xc = x(1:calibRows);
        if mean(isfinite(xc)) >= 0.5 && ...
                abs(median(xc, 'omitnan') - refF) < 1
            peerFreqUsed{end+1} = peerFreqNames{p}; %#ok<SAGROW>
        end
    end
end

peerVoltUsed = {};
for p = 1:numel(peerVoltNames)
    if ismember(peerVoltNames{p}, vars)
        x = double(AttackedData.(peerVoltNames{p}));
        xc = x(1:calibRows);
        if mean(isfinite(xc)) >= 0.5 && ...
                median(xc, 'omitnan') > 0.5 * refV
            peerVoltUsed{end+1} = peerVoltNames{p}; %#ok<SAGROW>
        end
    end
end

peerNames = [peerFreqUsed, peerVoltUsed];
fprintf('Peer frequency signals: %s\n', strjoin(peerFreqUsed, ', '));
fprintf('Peer voltage signals:   %s\n', strjoin(peerVoltUsed, ', '));

% Setup check only (labels are NOT used for detection):
GTcheck = readtable(groundTruthFile, 'VariableNamingRule', 'preserve');
assert(~any(GTcheck.AttackLabel(1:calibRows) == 1), ...
    'Attacks found in calibration rows. Use the same calibRows in Step 21.');
clear GTcheck

%% 22.4 FEATURE 1: CAUSAL ROBUST STATISTICAL RESIDUAL
Z = nan(N, nS);
localScale = nan(1, nS);
zThr = inf(1, nS);

for j = 1:nS
    res = X(:,j) - movmedian(X(:,j), [W 0], 'omitnan');
    v = res(1:calibRows);
    v = v(isfinite(v));

    if numel(v) >= 10
        s = madScale(v);
        if ~(s > 0), s = std(v); end
        if ~(s > 0), s = eps; end
        localScale(j) = s;
        zThr(j) = max(zMin, pctl(abs(v)/s, calibQuant));
        Z(:,j) = res / s;
    end
end

statFlag  = abs(Z) > zThr;
statCount = sum(statFlag, 2);
rawStat   = statCount >= minFlagged;

%% 22.5 FEATURE 2: CROSS-PMU FREQUENCY CONSISTENCY
fB = X(:, idxF);
crossThr = Inf;

if ~isempty(peerFreqUsed)
    FPm = nan(N, numel(peerFreqUsed));
    for p = 1:numel(peerFreqUsed)
        FPm(:,p) = double(AttackedData.(peerFreqUsed{p}));
    end

    fPeer = median(FPm, 2, 'omitnan');
    rc = fB - fPeer;
    crossOff = movmedian(rc, [Wcross 0], 'omitnan');
    crossRes = rc - crossOff;

    v = crossRes(1:calibRows); v = v(isfinite(v));
    if numel(v) >= 10
        s = madScale(v); if ~(s > 0), s = std(v); end
        crossThr = max(zMin*s, pctl(abs(v), calibQuant));
    end

    crossFlag = abs(crossRes) > crossThr;
else
    fPeer = nan(N,1);
    crossOff = zeros(N,1);
    crossFlag = false(N,1);
    warning('No peer frequency available: cross-PMU check disabled.');
end

peerAvail = isfinite(fPeer);

%% 22.5b FEATURE 2b: CROSS-PMU VOLTAGE CONSISTENCY   [UPDATE v2]
% Mean BESS phase voltage minus median peer-bus voltage. A grid-wide
% voltage change moves both buses together; a voltage-only attack on
% the BESS PMU breaks this relation.
crossVThr = Inf;
crossVFlag = false(N,1);
vPeer = nan(N,1);
vOff = zeros(N,1);

if ~isempty(peerVoltUsed)
    VPm = nan(N, numel(peerVoltUsed));
    for p = 1:numel(peerVoltUsed)
        VPm(:,p) = double(AttackedData.(peerVoltUsed{p}));
    end

    vPeer = median(VPm, 2, 'omitnan');
    rv = mean(X(:, idxV), 2, 'omitnan') - vPeer;
    vOff = movmedian(rv, [Wcross 0], 'omitnan');
    vRes = rv - vOff;

    v = vRes(1:calibRows); v = v(isfinite(v));
    if numel(v) >= 10
        s = madScale(v); if ~(s > 0), s = std(v); end
        crossVThr = max(zMin*s, pctl(abs(v), calibQuant));
        crossVFlag = abs(vRes) > crossVThr;
    end
end

%% 22.6 FEATURE 3: ROCOF PHYSICAL LIMIT
df = [NaN; diff(fB)] / Ts;
v = df(1:calibRows); v = v(isfinite(v));
rocofThr = Inf;
if numel(v) >= 10
    s = madScale(v); if ~(s > 0), s = std(v); end
    rocofThr = max(zMin*s, rocofFactor * pctl(abs(v), rocofQuant));
end
rocofFlag = abs(df) > rocofThr;

%% 22.7 FEATURE 4: THREE-PHASE VOLTAGE UNBALANCE
V3 = X(:, idxV);
vufThr = Inf;
vufFlag = false(N,1);

if size(V3,2) >= 2
    av = mean(V3, 2, 'omitnan');
    vuf = (max(V3, [], 2) - min(V3, [], 2)) ./ av;
    vuf(sum(isfinite(V3), 2) < 2 | ~(av > 0)) = NaN;
    vufRes = vuf - movmedian(vuf, [W 0], 'omitnan');

    v = vufRes(1:calibRows); v = v(isfinite(v));
    if numel(v) >= 10
        s = madScale(v); if ~(s > 0), s = std(v); end
        vufThr = max(zMin*s, pctl(abs(v), calibQuant));
        vufFlag = abs(vufRes) > vufThr;
    end
end

%% 22.8 FEATURE 5: REPLAY SEARCH WITH UNKNOWN LAG
Xn = X(:, replayIdx) ./ localScale(replayIdx);
act = any(movstd(Xn, [replayM-1 0], 0, 1, 'omitnan') > replayMinAct, 2);
replayFlag = false(N,1);
lagMax = min(replayLagMax, floor(N/2));

fprintf('Replay search over lags %d-%d rows ...\n', replayLagMin, lagMax);

for lag = replayLagMin:lagMax
    d = max(abs(Xn(lag+1:N, :) - Xn(1:N-lag, :)), [], 2);
    match = (d < replayTol) & act(lag+1:N);
    endWin = movsum(double(match), [replayM-1 0]) >= replayM;

    if any(endWin)
        e = false(N,1);
        e(find(endWin) + lag) = true;
        replayFlag = replayFlag | (movsum(double(e), [0 replayM-1]) > 0);
    end
end

%% 22.9 FEATURE 6: PEER DISTURBANCE (is the grid itself disturbed?)
peerDisturb = false(N,1);

for p = 1:numel(peerNames)
    x = double(AttackedData.(peerNames{p}));
    res = x - movmedian(x, [W 0], 'omitnan');
    v = res(1:calibRows); v = v(isfinite(v));

    if numel(v) < 10, continue; end

    s = madScale(v); if ~(s > 0), s = std(v); end
    if ~(s > 0), continue; end
    thrP = max(zMin, pctl(abs(v)/s, calibQuant));
    peerDisturb = peerDisturb | (abs(res/s) > thrP);
end

%% 22.10 DECISION FUSION
localAnom     = rawStat | rocofFlag | vufFlag;
physFlag      = crossFlag | crossVFlag | rocofFlag | vufFlag | replayFlag;
% Anomaly also seen by peers and consistent with them = physical event
physicalEvent = localAnom & peerDisturb & ~crossFlag & ~crossVFlag & ~replayFlag;
rawConcern    = (rawStat | physFlag) & ~physicalEvent;

Concern  = persistFn(rawConcern);
StatOnly = persistFn(rawStat);
PhysOnly = persistFn(physFlag & ~physicalEvent);

insuff = sum(isfinite(X), 2) < 2;
Concern(insuff) = false;
StatOnly(insuff) = false;
PhysOnly(insuff) = false;

Class = repmat("Normal", N, 1);
Class(physicalEvent) = "Physical_Event";
Class(Concern) = "Cyber_Integrity_Concern";
Class(insuff) = "Insufficient_Data";

% Baseline: old Step-16 rule applied to the attacked data
BF = false(N, nS);
for j = 1:nS
    x = X(:,j);
    v = x(isfinite(x));
    if numel(v) < 10, continue; end
    med = median(v);
    md = median(abs(v - med));
    if md > 0
        z = 0.6745 * (x - med) / md;
    else
        sd = std(v);
        if sd > 0, z = (x - med) / sd; else, continue; end
    end
    BF(:,j) = abs(z) > 3.5;
end
BaselineConcern = sum(BF, 2) >= 2;

fprintf('Thresholds | cross f = %.4g | cross V = %.4g | ROCOF = %.4g | VUF = %.4g\n', ...
    crossThr, crossVThr, rocofThr, vufThr);
disp(table(string(signalNames(:)), localScale(:), zThr(:), ...
    'VariableNames', {'Signal','LocalNoiseScale','RobustZThreshold'}));

% Sample-level detector output (used by Step 22O)
SampleDecisions = table((1:N)', statCount, crossFlag, crossVFlag, rocofFlag, ...
    vufFlag, replayFlag, peerDisturb, physicalEvent, Concern, ...
    StatOnly, PhysOnly, BaselineConcern, Class, fPeer, crossOff, ...
    peerAvail, vPeer, vOff, 'VariableNames', {'SampleRow','StatCount','CrossFlag', ...
    'CrossVFlag','RocofFlag','VufFlag','ReplayFlag','PeerDisturb','PhysicalEvent', ...
    'Concern','StatOnly','PhysOnly','BaselineConcern','Class', ...
    'FPeer','CrossOffset','PeerAvail','VPeer','VOffset'});

writetable(SampleDecisions, fullfile(baseFolder, ...
    'Step22_SampleDecisions_sigId6001.csv'));

fprintf('Samples triggering integrity concern: %d\n', sum(Concern));

%% 22.11 EVALUATION (ground truth used ONLY here)
GroundTruth = readtable(groundTruthFile, 'VariableNamingRule', 'preserve');
Ev = readtable(eventsFile, 'VariableNamingRule', 'preserve');
Ev.Type = string(Ev.Type);
Ev.Target = string(Ev.Target);

assert(height(GroundTruth) == N, 'Ground truth and data row counts differ.');

y = double(GroundTruth.AttackLabel(:)) == 1;
AttackTypeName = string(GroundTruth.AttackTypeName(:));

evalMask = false(N,1);
evalMask(calibRows+1:end) = true;    % calibration rows excluded

methodNames = ["Proposed_Full"; "Ablation_StatOnly"; ...
               "Ablation_PhysicsOnly"; "Baseline_Step16_GlobalZ"];
preds = {Concern, StatOnly, PhysOnly, BaselineConcern};
nM = numel(preds);

confM = @(yy, pp) [sum(yy & pp), sum(~yy & ~pp), sum(~yy & pp), sum(yy & ~pp)];
precF = @(c) c(1) / max(c(1) + c(3), 1);
recF  = @(c) c(1) / max(c(1) + c(4), 1);
specF = @(c) c(2) / max(c(2) + c(3), 1);
f1F   = @(c) 2*precF(c)*recF(c) / max(precF(c) + recF(c), eps);
fprF  = @(c) c(3) / max(c(3) + c(2), 1);
accF  = @(c) (c(1) + c(2)) / max(sum(c), 1);
mccF  = @(c) (c(1)*c(2) - c(3)*c(4)) / ...
    max(sqrt((c(1)+c(3))*(c(1)+c(4))*(c(2)+c(3))*(c(2)+c(4))), eps);

% ---- Event-level detection and delay ----
yDil = movmax(double(y), [eventTolAfter 0]) > 0;
normalHours = sum(~y & evalMask) * Ts / 3600;

nEv = height(Ev);
EventDetected = false(nEv, nM);
EventDelay_s = nan(nEv, nM);
FalseAlarmsPerHour = zeros(nM, 1);

for mth = 1:nM
    pr = preds{mth};

    for e = 1:nEv
        rows = Ev.StartRow(e):min(N, Ev.EndRow(e) + eventTolAfter);
        kk = find(pr(rows), 1);
        if ~isempty(kk)
            EventDetected(e, mth) = true;
            EventDelay_s(e, mth) = (kk - 1) * Ts;
        end
    end

    fa = pr & ~yDil & evalMask;
    FalseAlarmsPerHour(mth) = sum(fa & ~[false; fa(1:end-1)]) / ...
        max(normalHours, eps);
end

% ---- Window-based validation (200 rows, stride 50) ----
WindowLength = 200;
WindowStride = 50;
GTAttackFraction = 0.50;
DetectionFraction = 0.10;

WindowStart = ((calibRows+1):WindowStride:(N-WindowLength+1))';
nWindows = numel(WindowStart);
WindowEnd = WindowStart + WindowLength - 1;

GTAttackPercent = zeros(nWindows,1);
ConcernPercent = nan(nWindows,1);
BaselineConcernPercent = nan(nWindows,1);
EvaluableSamples = zeros(nWindows,1);
GTWindowLabel = zeros(nWindows,1);
WindowType = strings(nWindows,1);
PredWin = zeros(nWindows, nM);

for w = 1:nWindows
    rows = WindowStart(w):WindowEnd(w);

    GTAttackPercent(w) = mean(y(rows));
    GTWindowLabel(w) = GTAttackPercent(w) >= GTAttackFraction;

    ok = rows(~insuff(rows));
    EvaluableSamples(w) = numel(ok);

    for mth = 1:nM
        if ~isempty(ok)
            PredWin(w, mth) = mean(preds{mth}(ok)) >= DetectionFraction;
        end
    end

    if ~isempty(ok)
        ConcernPercent(w) = mean(Concern(ok));
        BaselineConcernPercent(w) = mean(BaselineConcern(ok));
    end

    aRows = rows(y(rows));
    if ~isempty(aRows)
        [uT, ~, gid] = unique(AttackTypeName(aRows));
        [~, mx] = max(accumarray(gid, 1));
        WindowType(w) = uT(mx);
    else
        WindowType(w) = "Normal";
    end
end

validWindow = EvaluableSamples > 0;
PredWindowLabel = PredWin(:, 1);
BaselinePredWindowLabel = PredWin(:, 4);

% ---- Method comparison ----
Win_F1 = zeros(nM,1); Win_Recall = zeros(nM,1); Win_FPR = zeros(nM,1);
Smp_F1 = zeros(nM,1); Smp_Recall = zeros(nM,1); Smp_FPR = zeros(nM,1);
EventDetectionRate = zeros(nM,1); MeanDelay_s = nan(nM,1);

for mth = 1:nM
    cw = confM(GTWindowLabel(validWindow) == 1, PredWin(validWindow, mth) == 1);
    cs = confM(y(evalMask), preds{mth}(evalMask));

    Win_F1(mth) = f1F(cw); Win_Recall(mth) = recF(cw); Win_FPR(mth) = fprF(cw);
    Smp_F1(mth) = f1F(cs); Smp_Recall(mth) = recF(cs); Smp_FPR(mth) = fprF(cs);
    EventDetectionRate(mth) = mean(EventDetected(:, mth));
    if any(EventDetected(:, mth))
        MeanDelay_s(mth) = mean(EventDelay_s(EventDetected(:, mth), mth));
    end
end

MethodComparison = table(methodNames, Win_F1, Win_Recall, Win_FPR, ...
    Smp_F1, Smp_Recall, Smp_FPR, EventDetectionRate, MeanDelay_s, ...
    FalseAlarmsPerHour, 'VariableNames', {'Method','Window_F1', ...
    'Window_Recall','Window_FPR','Sample_F1','Sample_Recall', ...
    'Sample_FPR','EventDetectionRate','MeanDetectionDelay', ...
    'FalseAlarmsPerHour'});

% ---- Proposed method: performance table (names used by Step 23) ----
cw = confM(GTWindowLabel(validWindow) == 1, PredWindowLabel(validWindow) == 1);
cs = confM(y(evalMask), Concern(evalMask));

TP = cw(1); TN = cw(2); FP = cw(3); FN = cw(4);

Metric = ["TP";"TN";"FP";"FN";"Accuracy";"Precision";"Recall"; ...
    "Specificity";"F1Score";"FalsePositiveRate";"FalseNegativeRate"; ...
    "BalancedAccuracy";"MCC";"Sample_Precision";"Sample_Recall"; ...
    "Sample_F1";"Sample_FPR";"EventDetectionRate"; ...
    "MeanDetectionDelay";"FalseAlarmsPerHour"];

Value = [TP; TN; FP; FN; accF(cw); precF(cw); recF(cw); specF(cw); ...
    f1F(cw); fprF(cw); FN/max(FN+TP,1); (recF(cw)+specF(cw))/2; ...
    mccF(cw); precF(cs); recF(cs); f1F(cs); fprF(cs); ...
    EventDetectionRate(1); MeanDelay_s(1); FalseAlarmsPerHour(1)];

PerformanceTable = table(Metric, Value);

% ---- Attack-type results (proposed method) ----
TypeName = unique(Ev.Type, 'stable');
nT = numel(TypeName);
Events = zeros(nT,1); DetectedEvents = zeros(nT,1);
DetectionRate = nan(nT,1); TypeMeanDelay = nan(nT,1);
TypeWindows = zeros(nT,1); DetectedWindows = zeros(nT,1);
TypeDetectionRate = nan(nT,1);

for k = 1:nT
    sel = Ev.Type == TypeName(k);
    Events(k) = sum(sel);
    DetectedEvents(k) = sum(EventDetected(sel, 1));
    DetectionRate(k) = DetectedEvents(k) / max(Events(k), 1);
    if DetectedEvents(k) > 0
        TypeMeanDelay(k) = mean(EventDelay_s(sel & EventDetected(:,1), 1));
    end

    isTypeWin = WindowType == TypeName(k) & GTWindowLabel == 1 & validWindow;
    TypeWindows(k) = sum(isTypeWin);
    DetectedWindows(k) = sum(isTypeWin & PredWindowLabel == 1);
    if TypeWindows(k) > 0
        TypeDetectionRate(k) = DetectedWindows(k) / TypeWindows(k);
    end
end

AttackTypePerformance = table(TypeName, Events, DetectedEvents, ...
    DetectionRate, TypeMeanDelay, TypeWindows, DetectedWindows, ...
    TypeDetectionRate);

% ---- Event table for all methods ----
EventDetection = table();
for mth = 1:nM
    EventDetection = [EventDetection; table( ...
        Ev.EventID, Ev.Type, Ev.Target, repmat(methodNames(mth), nEv, 1), ...
        EventDetected(:, mth), EventDelay_s(:, mth), ...
        'VariableNames', {'EventID','Type','Target','Method', ...
        'Detected','DetectionDelay'})]; %#ok<AGROW>
end

disp(' ');
disp('===== STEP-22 METHOD COMPARISON =====');
disp(MethodComparison);
disp('===== STEP-22 PROPOSED METHOD METRICS =====');
disp(PerformanceTable);
disp('===== SYNTHETIC ATTACK-TYPE RESULTS (PROPOSED) =====');
disp(AttackTypePerformance);

%% 22.12 SAVE OUTPUTS
WindowResults = table(WindowStart, WindowEnd, GTAttackPercent, ...
    ConcernPercent, BaselineConcernPercent, EvaluableSamples, ...
    GTWindowLabel, PredWindowLabel, BaselinePredWindowLabel, WindowType);

writetable(WindowResults, fullfile(baseFolder, ...
    'Step22_WindowValidation_sigId6001.csv'));
writetable(PerformanceTable, fullfile(baseFolder, ...
    'Step22_PerformanceMetrics_sigId6001.csv'));
writetable(AttackTypePerformance, fullfile(baseFolder, ...
    'Step22_AttackTypePerformance_sigId6001.csv'));
writetable(MethodComparison, fullfile(baseFolder, ...
    'Step22_MethodComparison_sigId6001.csv'));
writetable(EventDetection, fullfile(baseFolder, ...
    'Step22_EventDetection_sigId6001.csv'));

fprintf('\nStep 22 output files saved in:\n%s\n', baseFolder);
disp('STEP 22 COMPLETED.');
disp(['Note: results evaluate synthetic injected scenarios only; they ' ...
      'do not establish performance on real cyberattacks.']);


%% STEP-22A: WINDOW LABEL SANITY CHECK

disp(' ');
disp('======= STEP-22A: WINDOW LABEL SANITY CHECK =======');

fprintf('Total windows: %d (evaluable: %d)\n', height(WindowResults), sum(validWindow));
fprintf('Ground-truth attack windows: %d\n', sum(WindowResults.GTWindowLabel == 1));
fprintf('Ground-truth normal windows: %d\n', sum(WindowResults.GTWindowLabel == 0));
fprintf('Predicted attack windows (proposed): %d\n', sum(WindowResults.PredWindowLabel == 1));
fprintf('Predicted attack windows (baseline): %d\n', sum(WindowResults.BaselinePredWindowLabel == 1));


%% STEP-22B: FALSE-POSITIVE AND MISSED-EVENT DIAGNOSTIC
% [FIX] Replaces old 22C-22K, which used hard-coded row ranges
%       (17201-18850, 25151-26350) tied to the old fixed attacks.

disp(' ');
disp('======= STEP-22B: FALSE-POSITIVE / MISSED-EVENT DIAGNOSTIC =======');

fpRows = Concern & ~yDil & evalMask;
fprintf('False-positive concern samples: %d\n', sum(fpRows));

if any(fpRows)
    FeatureName = ["Statistical (>=2 signals)"; "Cross-PMU frequency"; ...
                   "Cross-PMU voltage"; "ROCOF"; "Voltage unbalance"; "Replay match"];
    SamplesInFP = [sum(rawStat(fpRows)); sum(crossFlag(fpRows)); ...
                   sum(crossVFlag(fpRows)); sum(rocofFlag(fpRows)); ...
                   sum(vufFlag(fpRows)); sum(replayFlag(fpRows))];
    disp('Which feature fired in false-positive samples:');
    disp(table(FeatureName, SamplesInFP));
end

missed = ~EventDetected(:, 1);
if any(missed)
    disp('Missed attack events (proposed method):');
    disp(Ev(missed, :));
else
    disp('All attack events detected by the proposed method.');
end


%% STEP-22C: INJECTION ALIGNMENT CHECK (evaluation only)
% [FIX] Generic version of old 22D/22E/22F/22J/22J1: uses the event
%       table instead of hard-coded rows.

disp(' ');
disp('======= STEP-22C: INJECTION ALIGNMENT CHECK =======');

cleanFile = fullfile(baseFolder, 'sigId-6001-PMU_cleaned.csv');
assert(isfile(cleanFile), 'Clean file not found: %s', cleanFile);

CleanData = readtable(cleanFile, 'VariableNamingRule', 'preserve');
assert(height(CleanData) == N, 'Clean and attacked row counts differ.');

Xc = nan(N, nS);
for j = 1:nS
    Xc(:,j) = double(CleanData.(signalNames{j}));
end

changed = isfinite(X) & isfinite(Xc) & abs(X - Xc) > 1e-10;

EventChangedSignals = strings(nEv,1);
for e = 1:nEv
    rows = Ev.StartRow(e):Ev.EndRow(e);
    EventChangedSignals(e) = strjoin(string(signalNames(any(changed(rows,:), 1))), ', ');
end
disp(table(Ev.EventID, Ev.Type, Ev.Target, EventChangedSignals, ...
    'VariableNames', {'EventID','Type','Target','ChangedSignals'}));

outsideChanged = sum(changed(~y, :), 1);
disp('Changed rows OUTSIDE attack windows (must be 0):');
disp(array2table(outsideChanged, 'VariableNames', ...
    matlab.lang.makeValidName(signalNames)));

if any(outsideChanged > 0)
    warning('Attacked data differs from clean data outside attack windows.');
end


%% STEP-22D: BASELINE STABILITY AND REGIME DIAGNOSTIC (was 22L)
% Needs Xc, N, nS, signalNames from Step 22 / 22C (run those first).
% [FIX] Regions are now the first/middle/last third of the file
%       instead of hard-coded row ranges.

disp(' ');
disp('======= STEP-22D: BASELINE STABILITY =======');

third = floor(N/3);
Regions = [1 third; third+1 2*third; 2*third+1 N];
RegionNames = ["FirstThird"; "MiddleThird"; "LastThird"];

Result = table();

for s = 1:nS

    sig = signalNames{s};
    x = Xc(:, s);

    reference = x(1:min(2000, N));
    reference = reference(isfinite(reference));

    if numel(reference) < 10
        warning('Insufficient baseline data for %s', sig);
        continue;
    end

    refMedian = median(reference);
    refScale = 1.4826 * median(abs(reference - refMedian));

    if ~isfinite(refScale) || refScale <= eps(max(1,abs(refMedian)))
        refScale = std(reference);
    end

    for r = 1:size(Regions,1)

        segment = x(Regions(r,1):Regions(r,2));
        segment = segment(isfinite(segment));

        if isempty(segment)
            continue;
        end

        if refScale > 0 && isfinite(refScale)
            shift = (median(segment) - refMedian) / refScale;
        else
            shift = NaN;
        end

        Result = [Result; table( ...
            string(sig), RegionNames(r), numel(segment), ...
            refMedian, refScale, median(segment), std(segment), shift, ...
            'VariableNames', {'Signal','Region','ValidSamples', ...
            'ReferenceMedian','ReferenceScale','RegionMedian', ...
            'RegionStd','MedianShiftInScale'})]; %#ok<AGROW>
    end
end

disp(Result);
writetable(Result, fullfile(baseFolder, 'Step22D_BaselineStability_sigId6001.csv'));
disp('STEP-22D completed.');


%% STEP-22E: ROLLING BASELINE STABILITY CHECK (was 22M)
% [FIX] Uses the CLEANED file (old version read the raw CSV).

disp(' ');
disp('======= STEP-22E: ROLLING BASELINE STABILITY =======');

referenceRows = 1:min(2000, N);
windowSize = 1000;
stepSize = 500;

rollResult = table();

for s = 1:nS

    sig = signalNames{s};
    x = Xc(:, s);

    ref = x(referenceRows);
    ref = ref(isfinite(ref));

    if numel(ref) < 100
        warning('Insufficient reference samples for %s', sig);
        continue;
    end

    refMedian = median(ref);
    refScale = 1.4826 * median(abs(ref - refMedian));

    if ~isfinite(refScale) || refScale <= eps(max(1,abs(refMedian)))
        refScale = std(ref, 0);
    end

    if ~isfinite(refScale) || refScale <= 0
        warning('Cannot estimate reference scale for %s', sig);
        continue;
    end

    starts = 1:stepSize:(N - windowSize + 1);

    for w = 1:numel(starts)

        firstRow = starts(w);
        lastRow = firstRow + windowSize - 1;

        segment = x(firstRow:lastRow);
        segment = segment(isfinite(segment));

        if numel(segment) < 100
            continue;
        end

        segMedian = median(segment);
        segScale = 1.4826 * median(abs(segment - segMedian));

        rollResult = [rollResult; table( ...
            string(sig), firstRow, lastRow, numel(segment), ...
            refMedian, refScale, segMedian, segScale, ...
            (segMedian - refMedian) / refScale, ...
            'VariableNames', {'Signal','WindowStart','WindowEnd', ...
            'ValidSamples','ReferenceMedian','ReferenceScale', ...
            'WindowMedian','WindowRobustScale', ...
            'MedianShiftInReferenceScale'})]; %#ok<AGROW>
    end
end

writetable(rollResult, fullfile(baseFolder, ...
    'Step22E_RollingBaselineStability_sigId6001.csv'));

disp('First 30 rows:');
disp(rollResult(1:min(30, height(rollResult)), :));
disp('STEP-22E completed.');


%% STEP-22F: SUMMARY OF ROLLING BASELINE SHIFTS (was 22N)
% Large shifts justify the CAUSAL rolling baseline used in Step 22.

disp(' ');
disp('======= STEP-22F: ROLLING SHIFT SUMMARY =======');

sigList = unique(string(rollResult.Signal), 'stable');
ShiftSummary = table();

for k = 1:numel(sigList)

    Sg = rollResult(string(rollResult.Signal) == sigList(k), :);
    shift = Sg.MedianShiftInReferenceScale;
    ok = isfinite(shift);
    Sg = Sg(ok, :);
    shift = shift(ok);

    if isempty(shift)
        continue;
    end

    [maxPositive, ip] = max(shift);
    [maxNegative, in] = min(shift);

    ShiftSummary = [ShiftSummary; table( ...
        sigList(k), height(Sg), ...
        maxPositive, Sg.WindowStart(ip), Sg.WindowEnd(ip), ...
        maxNegative, Sg.WindowStart(in), Sg.WindowEnd(in), ...
        median(abs(shift)), ...
        'VariableNames', {'Signal','WindowsEvaluated', ...
        'MaxPositiveShift','PositiveWindowStart','PositiveWindowEnd', ...
        'MaxNegativeShift','NegativeWindowStart','NegativeWindowEnd', ...
        'MedianAbsoluteShift'})]; %#ok<AGROW>
end

writetable(ShiftSummary, fullfile(baseFolder, ...
    'Step22F_RollingShiftSummary_sigId6001.csv'));
disp(ShiftSummary);
disp('STEP-22F completed.');


%% =========================================================
% STEP-22O: DECISION-INTEGRITY LAYER
% [FIX] Old Step-22O built EstimatedState with the SAME equation and
%       inputs as xControlled, so EstimationError was always 0 and
%       EstimationAccuracy always 1. CloudFeedback = Accuracy and the
%       SecureTrackingIndex weights were arbitrary. It is replaced by
%       a measurable decision-integrity test:
%         clean decision  vs  attacked decision (no defense)
%                         vs  secured decision (after mitigation)
%       for three operational decisions:
%         (a) BESS frequency-response dispatch (droop + deadband)
%         (b) voltage alarm (+/- 5 %)
%         (c) over-current trip
%       Decision rules are ASSUMED operating rules: state them in
%       the paper. Clean data / labels are used ONLY for evaluation.
% =========================================================

disp(' ');
disp('======= STEP-22O: DECISION-INTEGRITY LAYER =======');

baseFolder = 'D:\MATLAB CODE\PMU Dataset\Step4_Cleaned';

attackedFile = fullfile(baseFolder, 'Step21_SyntheticAttacked_sigId6001.csv');
cleanFile    = fullfile(baseFolder, 'sigId-6001-PMU_cleaned.csv');
gtFile       = fullfile(baseFolder, 'Step21_GroundTruth_sigId6001.csv');
eventsFile   = fullfile(baseFolder, 'Step21_AttackEvents_sigId6001.csv');
sampleFile   = fullfile(baseFolder, 'Step22_SampleDecisions_sigId6001.csv');

assert(isfile(sampleFile), 'Run Step 22 first: %s', sampleFile);

calibRows     = 3000;    % must match Steps 21-22
deadbandHz    = 0.036;   % BESS frequency-response deadband (assumed)
droopFullHz   = 0.5;     % full BESS output at this deviation (assumed)
voltLimitPU   = 0.05;    % voltage alarm band (assumed)
currentMargin = 1.05;    % over-current limit = 1.05 x calib P99.9

pctl = @(v, p) interp1(linspace(0, 100, numel(v)), sort(v(:)), p);

Ta = readtable(attackedFile, 'VariableNamingRule', 'preserve');
Tc = readtable(cleanFile, 'VariableNamingRule', 'preserve');
GT = readtable(gtFile, 'VariableNamingRule', 'preserve');
Ev = readtable(eventsFile, 'VariableNamingRule', 'preserve');
SD = readtable(sampleFile, 'VariableNamingRule', 'preserve');
Ev.Type = string(Ev.Type);

N = height(Ta);
assert(height(Tc) == N && height(GT) == N && height(SD) == N, ...
    'Row counts of Step 21/22 outputs differ.');

vNames = {'BESS.va_m','BESS.vb_m','BESS.vc_m'};
iNames = {'BESS.ia_m','BESS.ib_m','BESS.ic_m'};
vNames = vNames(ismember(vNames, Ta.Properties.VariableNames));
iNames = iNames(ismember(iNames, Ta.Properties.VariableNames));

fA = double(Ta.('BESS.f'));
fC = double(Tc.('BESS.f'));

Va = nan(N,1); Vc = nan(N,1); Ia = nan(N,1); Ic = nan(N,1);
if ~isempty(vNames)
    Va = mean(double(Ta{:, vNames}), 2, 'omitnan');
    Vc = mean(double(Tc{:, vNames}), 2, 'omitnan');
end
if ~isempty(iNames)
    Ia = max(double(Ta{:, iNames}), [], 2);
    Ic = max(double(Tc{:, iNames}), [], 2);
end

% Nominal values from the attack-free calibration rows of measured data
fmed = median(fA(1:calibRows), 'omitnan');
[dmin, kNom] = min(abs([50 60] - fmed));
if dmin < 1
    fNom = 50 + 10*(kNom-1);
else
    fNom = fmed;
    warning('Median frequency %.4f Hz not near 50/60 Hz; median used.', fmed);
end
Vnom = median(Va(1:calibRows), 'omitnan');
iv = Ia(1:calibRows); iv = iv(isfinite(iv));
if numel(iv) >= 2
    Ilimit = currentMargin * pctl(iv, 99.9);
else
    Ilimit = Inf;
end

fprintf('fNom = %.4g Hz | Vnom = %.6g | Ilimit = %.6g\n', fNom, Vnom, Ilimit);

% ---- Mitigation: causal trusted-value substitution ----
concern = logical(double(SD.Concern));
peerAvail = logical(double(SD.PeerAvail));
peerDisturb = logical(double(SD.PeerDisturb));
fPeer = double(SD.FPeer);
crossOff = double(SD.CrossOffset);
vPeerS = double(SD.VPeer);      % [UPDATE v2]
vOffS = double(SD.VOffset);

fSec = fA; Vsec = Va; Isec = Ia;
lastF = NaN; lastV = NaN; lastI = NaN;

for i = 1:N
    if concern(i)
        % Frequency rebuilt from healthy peer PMUs when possible
        if peerAvail(i) && ~peerDisturb(i) && isfinite(crossOff(i))
            fSec(i) = fPeer(i) + crossOff(i);
        else
            fSec(i) = lastF;
        end
        % [UPDATE v2] Voltage rebuilt from healthy peer buses when possible
        if isfinite(vPeerS(i)) && ~peerDisturb(i) && isfinite(vOffS(i))
            Vsec(i) = vPeerS(i) + vOffS(i);
        else
            Vsec(i) = lastV;
        end
        Isec(i) = lastI;
    else
        if isfinite(fA(i)), lastF = fA(i); end
        if isfinite(Va(i)), lastV = Va(i); end
        if isfinite(Ia(i)), lastI = Ia(i); end
    end
end

% ---- Operational decisions: 1 = clean, 2 = no defense, 3 = secured ----
fList = {fC, fA, fSec};
VList = {Vc, Va, Vsec};
IList = {Ic, Ia, Isec};
Pcmd = cell(1,3); FState = cell(1,3); VAlarm = cell(1,3); Trip = cell(1,3);

for v = 1:3
    dev = fList{v} - fNom;
    eff = sign(dev) .* max(abs(dev) - deadbandHz, 0);
    P = -eff ./ (droopFullHz - deadbandHz);    % P > 0 discharge, P < 0 charge
    P = min(max(P, -1), 1);
    P(~isfinite(fList{v})) = NaN;
    Pcmd{v} = P;
    FState{v} = sign(P);                       % +1 / 0 / -1

    A = double(abs(VList{v} ./ Vnom - 1) > voltLimitPU);
    A(~isfinite(VList{v})) = NaN;
    VAlarm{v} = A;

    K = double(IList{v} > Ilimit);
    K(~isfinite(IList{v})) = NaN;
    Trip{v} = K;
end

% ---- Decision-integrity metrics (evaluation rows only) ----
y = double(GT.AttackLabel(:)) == 1;
evalMask = false(N,1);
evalMask(calibRows+1:end) = true;

agreeFn = @(a, b, msk) mean(a(msk) == b(msk));
rmseFn  = @(a, b, msk) sqrt(mean((a(msk & isfinite(a) & isfinite(b)) - ...
                                  b(msk & isfinite(a) & isfinite(b))).^2));

regionMasks = {y & evalMask, ~y & evalMask};
regionNames = ["Attack"; "Normal"];
dRows = {};

for r = 1:2
    rg = regionMasks{r};
    mF = rg & isfinite(Pcmd{1});
    mV = rg & isfinite(Vc);
    mI = rg & isfinite(Ic);

    fNo = agreeFn(FState{2}, FState{1}, mF); fSe = agreeFn(FState{3}, FState{1}, mF);
    vNo = agreeFn(VAlarm{2}, VAlarm{1}, mV); vSe = agreeFn(VAlarm{3}, VAlarm{1}, mV);
    tNo = agreeFn(Trip{2},   Trip{1},   mI); tSe = agreeFn(Trip{3},   Trip{1},   mI);

    dRows(end+1,:) = {regionNames(r), sum(rg), fNo, fSe, ...
        rmseFn(Pcmd{2}, Pcmd{1}, mF), rmseFn(Pcmd{3}, Pcmd{1}, mF), ...
        vNo, vSe, tNo, tSe, ...
        sum(FState{2}(mF) ~= FState{1}(mF)), sum(FState{3}(mF) ~= FState{1}(mF)), ...
        mean([fNo vNo tNo], 'omitnan'), mean([fSe vSe tSe], 'omitnan')}; %#ok<SAGROW>
end

DecisionIntegrity = cell2table(dRows, 'VariableNames', {'Region','Samples', ...
    'FreqDecisionAgree_NoDefense','FreqDecisionAgree_Secured', ...
    'Pcmd_RMSE_NoDefense','Pcmd_RMSE_Secured', ...
    'VoltAlarmAgree_NoDefense','VoltAlarmAgree_Secured', ...
    'TripAgree_NoDefense','TripAgree_Secured', ...
    'WrongFreqActions_NoDefense','WrongFreqActions_Secured', ...
    'DII_NoDefense','DII_Secured'});
DecisionIntegrity.Region = string(DecisionIntegrity.Region);

% ---- Per attack type ----
typeList = unique(Ev.Type, 'stable');
tRows = {};
for k = 1:numel(typeList)
    rg = false(N,1);
    sel = find(Ev.Type == typeList(k));
    for e = sel'
        rg(Ev.StartRow(e):Ev.EndRow(e)) = true;
    end
    rg = rg & evalMask;

    mF = rg & isfinite(Pcmd{1});
    mV = rg & isfinite(Vc);
    mI = rg & isfinite(Ic);

    dNo = mean([agreeFn(FState{2},FState{1},mF), agreeFn(VAlarm{2},VAlarm{1},mV), ...
                agreeFn(Trip{2},Trip{1},mI)], 'omitnan');
    dSe = mean([agreeFn(FState{3},FState{1},mF), agreeFn(VAlarm{3},VAlarm{1},mV), ...
                agreeFn(Trip{3},Trip{1},mI)], 'omitnan');

    tRows(end+1,:) = {typeList(k), sum(rg), dNo, dSe, ...
        rmseFn(Pcmd{2}, Pcmd{1}, mF), rmseFn(Pcmd{3}, Pcmd{1}, mF)}; %#ok<SAGROW>
end

DecisionByType = cell2table(tRows, 'VariableNames', {'AttackType','Samples', ...
    'DII_NoDefense','DII_Secured','Pcmd_RMSE_NoDefense','Pcmd_RMSE_Secured'});
DecisionByType.AttackType = string(DecisionByType.AttackType);

disp('--- Decision integrity (No defense vs Secured) ---');
disp(DecisionIntegrity);
disp('--- Decision integrity by attack type ---');
disp(DecisionByType);

% ---- Save ----
writetable(DecisionIntegrity, fullfile(baseFolder, ...
    'Step22O_DecisionIntegrity_sigId6001.csv'));
writetable(DecisionByType, fullfile(baseFolder, ...
    'Step22O_DecisionByAttackType_sigId6001.csv'));

DecisionSeries = table((1:N)', y, concern, fC, fA, fSec, ...
    Pcmd{1}, Pcmd{2}, Pcmd{3}, VAlarm{1}, VAlarm{2}, VAlarm{3}, ...
    Trip{1}, Trip{2}, Trip{3}, 'VariableNames', {'SampleRow','AttackLabel', ...
    'Concern','F_Clean','F_Attacked','F_Secured','Pcmd_Clean', ...
    'Pcmd_NoDefense','Pcmd_Secured','VoltAlarm_Clean', ...
    'VoltAlarm_NoDefense','VoltAlarm_Secured','Trip_Clean', ...
    'Trip_NoDefense','Trip_Secured'});
writetable(DecisionSeries, fullfile(baseFolder, ...
    'Step22O_DecisionTimeSeries_sigId6001.csv'));

% ---- Plot ----
rr = (calibRows+1:N)';
fig = figure('Color', 'w', 'Position', [80 60 1100 850]);

subplot(3,1,1);
plot(rr, fC(rr), 'k'); hold on;
plot(rr, fA(rr), 'r'); plot(rr, fSec(rr), 'b--'); hold off;
ylabel('BESS.f'); grid on;
legend('Clean', 'Attacked', 'Secured', 'Location', 'best');
title('STEP-22O: decision integrity (evaluation rows)');

subplot(3,1,2);
plot(rr, Pcmd{1}(rr), 'k'); hold on;
plot(rr, Pcmd{2}(rr), 'r'); plot(rr, Pcmd{3}(rr), 'b--'); hold off;
ylabel('BESS P_{cmd} (pu)'); grid on;
legend('Clean decision', 'No defense', 'Secured', 'Location', 'best');

subplot(3,1,3);
stairs(rr, double(y(rr)), 'k'); hold on;
stairs(rr, 1.1*double(concern(rr)), 'r'); hold off;
ylim([-0.1 1.3]); grid on; xlabel('Sample row');
legend('Ground truth (eval only)', 'Integrity concern', 'Location', 'best');

safeSave(fig, fullfile(baseFolder, 'Step22O_DecisionIntegrity_sigId6001.png'));   % [FIX]
close(fig);

disp('STEP-22O completed.');


%% ============================================================
% STEP-23: FINAL CPS OBJECTIVE EVALUATION
% Physics-based | NO AI / ML / DL
% [FIX] Reads only saved CSV files (no dependence on workspace
%       variables), no clc, Step-20 read from CSV, decision
%       integrity from Step 22O, three-layer summary from real
%       measured metrics.
% ============================================================

disp(' ');
disp('====================================================');
disp(' STEP-23: FINAL CPS OBJECTIVE EVALUATION');
disp('====================================================');

%% 23.1 FILES
baseFolder = 'D:\MATLAB CODE\PMU Dataset\Step4_Cleaned';

metricFile  = fullfile(baseFolder, 'Step22_PerformanceMetrics_sigId6001.csv');
windowFile  = fullfile(baseFolder, 'Step22_WindowValidation_sigId6001.csv');
typeFile    = fullfile(baseFolder, 'Step22_AttackTypePerformance_sigId6001.csv');
methodFile  = fullfile(baseFolder, 'Step22_MethodComparison_sigId6001.csv');
decFile     = fullfile(baseFolder, 'Step22O_DecisionIntegrity_sigId6001.csv');
decTypeFile = fullfile(baseFolder, 'Step22O_DecisionByAttackType_sigId6001.csv');
step20File  = fullfile(baseFolder, 'Step20_DecisionIntegrityPerformance_sigId6001.csv');

assert(isfile(metricFile), 'STEP-22 performance metrics file not found.');
assert(isfile(windowFile), 'STEP-22 window validation file not found.');
assert(isfile(typeFile), 'STEP-22 attack-type results file not found.');
assert(isfile(methodFile), 'STEP-22 method comparison file not found.');

M  = readtable(metricFile);
W  = readtable(windowFile);
A  = readtable(typeFile);
MC = readtable(methodFile);

metricNames = string(M.Metric);
getMetric = @(name) M.Value(find(metricNames == name, 1, 'first'));

%% 23.2 DETECTION METRICS (proposed method, window level)
requiredMetrics = ["TP";"TN";"FP";"FN"];
for k = 1:numel(requiredMetrics)
    assert(any(metricNames == requiredMetrics(k)), ...
        'Missing STEP-22 metric: %s', requiredMetrics(k));
end

TP = getMetric("TP"); TN = getMetric("TN");
FP = getMetric("FP"); FN = getMetric("FN");

Precision = TP / max(TP+FP,1);
Recall = TP / max(TP+FN,1);
Specificity = TN / max(TN+FP,1);
F1Score = 2*Precision*Recall / max(Precision+Recall,eps);
Accuracy = (TP+TN) / max(TP+TN+FP+FN,1);
FPR = FP / max(FP+TN,1);
FNR = FN / max(FN+TP,1);
BalancedAccuracy = (Recall+Specificity)/2;

MCCden = sqrt(double((TP+FP)*(TP+FN)*(TN+FP)*(TN+FN)));
if MCCden > 0
    MCC = (TP*TN-FP*FN)/MCCden;
else
    MCC = NaN;
end

% Event-level metrics written by Step 22
extraNames = ["Sample_Precision";"Sample_Recall";"Sample_F1";"Sample_FPR"; ...
              "EventDetectionRate";"MeanDetectionDelay";"FalseAlarmsPerHour"];
extraValues = nan(numel(extraNames),1);
for k = 1:numel(extraNames)
    kk = find(metricNames == extraNames(k), 1);
    if ~isempty(kk), extraValues(k) = M.Value(kk); end
end

DetectionMetrics = table( ...
    [["TP";"TN";"FP";"FN";"Accuracy";"Precision";"Recall"; ...
      "Specificity";"F1Score";"FPR";"FNR";"BalancedAccuracy";"MCC"]; extraNames], ...
    [[TP;TN;FP;FN;Accuracy;Precision;Recall;Specificity;F1Score; ...
      FPR;FNR;BalancedAccuracy;MCC]; extraValues], ...
    'VariableNames', {'Metric','Value'});

disp(' ');
disp('--- FINAL DETECTION METRICS (PROPOSED, ORACLE-FREE) ---');
disp(DetectionMetrics);

%% 23.3 METHOD COMPARISON
disp(' ');
disp('--- PROPOSED vs ABLATIONS vs OLD STEP-16 RULE ---');
disp(MC);

%% 23.4 ATTACK-TYPE DETECTION
disp(' ');
disp('--- ATTACK-TYPE DETECTION ---');
disp(A);
% A zero detection rate must remain visible; do not replace it.

%% 23.5 WINDOW-LEVEL VALIDATION SUMMARY
assert(all(ismember({'GTWindowLabel','PredWindowLabel'}, ...
    W.Properties.VariableNames)), 'Required window-label columns are missing.');

okW = W.EvaluableSamples > 0;
GTw = double(W.GTWindowLabel(okW));
PRw = double(W.PredWindowLabel(okW));

WindowSummary = table( ...
    sum(okW), sum(GTw==1), sum(GTw==0), sum(PRw==1), sum(PRw==0), ...
    sum(GTw==1 & PRw==1), sum(GTw==0 & PRw==0), ...
    sum(GTw==0 & PRw==1), sum(GTw==1 & PRw==0), ...
    'VariableNames', {'TotalWindows','ActualAttackWindows', ...
    'ActualNormalWindows','PredictedAttackWindows', ...
    'PredictedNormalWindows','TP','TN','FP','FN'});

disp(' ');
disp('--- WINDOW VALIDATION SUMMARY ---');
disp(WindowSummary);

%% 23.6 REAL-DATA INTEGRITY RESULTS (STEP 20)
if isfile(step20File)
    IntegrityTable = readtable(step20File);
    disp(' ');
    disp('--- STEP-20 REAL-DATA INTEGRITY SUMMARY ---');
    disp(IntegrityTable);
    writetable(IntegrityTable, fullfile(baseFolder, ...
        'Step23_IntegrityMetrics_sigId6001.csv'));
else
    warning('STEP-20 output not found: %s', step20File);
end

%% 23.7 DECISION INTEGRITY (STEP 22O)
DII_No = NaN; DII_Sec = NaN;

if isfile(decFile)
    DecTable = readtable(decFile);
    disp(' ');
    disp('--- DECISION INTEGRITY: NO DEFENSE vs SECURED ---');
    disp(DecTable);

    aRow = strcmp(string(DecTable.Region), "Attack");
    if any(aRow)
        DII_No  = DecTable.DII_NoDefense(aRow);
        DII_Sec = DecTable.DII_Secured(aRow);
    end

    if isfile(decTypeFile)
        disp('--- DECISION INTEGRITY BY ATTACK TYPE ---');
        disp(readtable(decTypeFile));
    end

    writetable(DecTable, fullfile(baseFolder, ...
        'Step23_DecisionIntegrity_sigId6001.csv'));
else
    warning('STEP-22O output not found. Run STEP-22O first: %s', decFile);
end

%% 23.8 THREE-LAYER CPS SUMMARY (measured values only)
% [FIX] Replaces the old Cloud/Edge/Device scores, which were
%       relabelled copies of Accuracy.
Layer = ["Measurement (PMU)"; "Measurement (PMU)"; ...
         "Integrity decision"; "Integrity decision"; "Integrity decision"; ...
         "Operational decision"; "Operational decision"];
LayerMetric = ["Sample_Recall"; "Sample_FPR"; ...
               "EventDetectionRate"; "MeanDetectionDelay"; "FalseAlarmsPerHour"; ...
               "DII_NoDefense (attack rows)"; "DII_Secured (attack rows)"];
LayerValue = [extraValues(2); extraValues(4); ...
              extraValues(5); extraValues(6); extraValues(7); ...
              DII_No; DII_Sec];
LayerSource = ["Step 22"; "Step 22"; "Step 22"; "Step 22"; "Step 22"; ...
               "Step 22O"; "Step 22O"];

LayerSummary = table(Layer, LayerMetric, LayerValue, LayerSource, ...
    'VariableNames', {'Layer','Metric','Value','Source'});

disp(' ');
disp('--- THREE-LAYER CPS SUMMARY ---');
disp(LayerSummary);

%% 23.9 COMMUNICATION METRICS
% Do not fabricate PDR, latency, throughput or packet-loss values.
CommunicationMetrics = table( ...
    ["PacketDeliveryRatio";"CommunicationLatency"; ...
     "Throughput";"PacketLossRate"], ...
    ["NOT MEASURED";"NOT MEASURED";"NOT MEASURED";"NOT MEASURED"], ...
    'VariableNames', {'Metric','Status'});

disp(' ');
disp('--- COMMUNICATION METRICS STATUS ---');
disp(CommunicationMetrics);

%% 23.10 EXPORT FINAL REPORT
writetable(DetectionMetrics, fullfile(baseFolder, ...
    'Step23_FinalDetectionMetrics_sigId6001.csv'));
writetable(WindowSummary, fullfile(baseFolder, ...
    'Step23_WindowSummary_sigId6001.csv'));
writetable(MC, fullfile(baseFolder, ...
    'Step23_MethodComparison_sigId6001.csv'));
writetable(LayerSummary, fullfile(baseFolder, ...
    'Step23_ThreeLayerSummary_sigId6001.csv'));
writetable(CommunicationMetrics, fullfile(baseFolder, ...
    'Step23_CommunicationMetrics_Status.csv'));

%% 23.11 FINAL STATUS
disp(' ');
disp('====================================================');
disp(' STEP-23 FINAL STATUS');
disp('====================================================');

fprintf('Window accuracy          : %.4f\n', Accuracy);
fprintf('Precision                : %.4f\n', Precision);
fprintf('Recall                   : %.4f\n', Recall);
fprintf('Specificity              : %.4f\n', Specificity);
fprintf('F1-score                 : %.4f\n', F1Score);
fprintf('False-positive rate      : %.4f\n', FPR);
fprintf('False-negative rate      : %.4f\n', FNR);
fprintf('Balanced accuracy        : %.4f\n', BalancedAccuracy);
fprintf('MCC                      : %.4f\n', MCC);
fprintf('Event detection rate     : %.4f\n', extraValues(5));
fprintf('Mean detection delay     : %.4g time units\n', extraValues(6));
fprintf('False alarms per hour    : %.4g\n', extraValues(7));
fprintf('Decision integrity (attack rows): no defense = %.4f | secured = %.4f\n', ...
    DII_No, DII_Sec);

disp(' ');
disp('Reports saved in:');
disp(baseFolder);

disp(['Evaluation uses synthetic-attack ground truth on one file with an ' ...
      'oracle-free detector. It does not by itself establish real-world ' ...
      'attack detection or measured network performance.']);

disp('STEP-23 COMPLETED.');


%% =====================================================================
%  SECURE DECISION-INTEGRITY FOR SMART-GRID PMU DATA
%  PART 3 (STEPS 24-33)  -  v14
%  Physics + robust statistics  |  NO AI / ML / DL
%
%  Part 3 reads only the Step-8 cleaned files in <dataFolder>\Step4_Cleaned,
%  so it can also be run alone (select from here to the end, F9) once
%  Steps 1-23 have been run at least once.
%
%  Steps:
%   STEP 24 : calibration files vs held-out test files, thresholds
%             calibrated on clean calibration files only
%   STEP 24B: design + operating point chosen on calibration files only
%   STEP 25 : false alarms on clean held-out files
%   STEP 26 : randomized attacks + detection (proposed, ablations,
%             old Step-16 rule)
%   STEP 27 : decision integrity (no defense vs secured)
%   STEP 28 : summary tables (mean +/- std AND pooled)
%   STEP 28B: [v12] paired significance tests (Wilcoxon + bootstrap CI)
%   STEP 29 : sensitivity of results to detector settings
%   STEP 30 : objective-compliance summary
%   STEP 31 : communication-level metrics
%   STEP 32 : paper figures
%   STEP 33 : three-layer CPS feedback loop
%
%  [v5] (1) row-level peer validity, (2) shorter cross-PMU voltage
%       offset window, (3) replay on first differences, (4) voting
%       fusion, (5) false alarms counted as alarm events, (6) 50 s
%       commissioning period, (7) pooled metrics in Step 28.
%  [v6] (8) strict causal replay detector, (9) threshold floor from the
%       calibration files, (10) smoothed peer substitution, (11) per-file
%       false-alarm diagnosis.  [v6.1] relaxed operating-point rule.
%  [v7] (12) design (fusion + alarm budget) chosen on calibration files
%       only, (13) edge quarantine ON/OFF chosen on calibration files.
%
%  [v8] CHANGES vs v7 (marked  % [v8]  in the code)
%   (14) EVENT DETECTION = ALARM ONSET. An attack counts as detected only
%        if an alarm STARTS between the attack start and attack end +
%        cfg.eventTolAfter. In v7 an alarm that was already on before
%        the attack (a false alarm) was also counted, which inflated
%        detection (delays of ~0 s in Fig 4 were impossible with K-of-M
%        persistence). All event-level numbers will be lower and honest.
%   (15) COMMON-MODE CURRENT CHECK. The three normalised phase-current
%        residuals are averaged (independent noise drops by ~sqrt(3);
%        an attack on the current group adds coherently) and a causal
%        rolling RMS over cfg.iCMwin rows is taken (an oscillating burst
%        becomes a steady level that survives persistence). It is a
%        STATISTICAL check: it joins the statistical layer, so the
%        Physics-only ablation stays physics-only. In v7 current had no
%        physics check (Ohm term b = 0), and current-only attacks were
%        detected in only 14 % of cases.
%   (16) OPTIONAL ATTACK SCALE. cfg.attackScale = 'global' (v7: pooled
%        robust scale) or 'local' (per-file local measurement noise), so
%        "magnitude" can be made comparable across files and signal
%        groups. Recommended as a second, sensitivity run.
%   (17) DISPLAY FIXES: shaded attack patches kept out of legends,
%        scenario names without TeX subscripts (Step 31B), magnitude
%        table in numeric order (Step 28), overlap note on Fig 7, label
%        "Cross-PMU voltage" (the Ohm term is reported only if used).
%   "Proposed_Full" in all tables = the design selected in Step 24B.
%
%  [v9] CHANGES vs v8 (marked  % [v9]; every change has an ON/OFF switch
%       in USER SETTINGS so it can be reported as an ablation). Attack
%       generation, seeds, splits and metric definitions are UNCHANGED,
%       so v8 and v9 numbers are directly comparable.
%   (18) SUSTAINED-BIAS CHECK: causal moving average (cfg.biasWin rows)
%        of the cross-PMU frequency and voltage residuals. Small, steady
%        biases (Stealthy FDIA, low magnitudes, gradual bias) that stay
%        under the per-sample threshold become visible once averaged.
%        Thresholds from clean calibration rows; scaled by lambda in 24B.
%   (19) DISTURBANCE-AWARE CROSS-PMU THRESHOLDS: while the PEER PMUs
%        show a real grid disturbance (and cfg.distHoldSec after it),
%        the cross-PMU thresholds are multiplied by cfg.distThrFactor.
%        Bus-to-bus transients of real events are a typical false-alarm
%        source; an attack on the BESS PMU does not disturb the peers.
%   (20) BOUNDED-IMPACT MITIGATION (decision layer only):
%        (a) clamp: the BESS frequency/voltage used for decisions may
%            differ from the peer-based estimate by at most the cross-PMU
%            threshold, even when NO alarm is raised;
%        (b) fast substitution: raw (not yet persistent) evidence for a
%            signal group already switches that group to the peer-based
%            estimate, held for cfg.mitHoldSec;
%        (c) optional whole-PMU distrust during a confirmed concern.
%        Detection metrics are not affected by (20); decision metrics are.
%   [v10] (22) RELATED-PAPER DETECTORS AS BASELINES, run on the SAME data,
%        attacks and seeds (fair comparison):
%        * Baseline_ChiSquare : residual chi-square test J = r'*S^-1*r
%          (Residual-Driven approach, Wu et al., IEEE TIFS 2023); r = the
%          causal residuals of the 7 BESS signals, S from clean
%          calibration rows, threshold = calibration percentile, same
%          K-of-M persistence as the proposed method.
%        * Baseline_Integral  : integral detector J = sum over a window of
%          the squared reconstructed attack (Sun et al., IEEE TIFS 2025);
%          reconstruction = BESS-minus-peer residual (f and V channels),
%          threshold = sup of J over clean calibration rows.
%   [v10] (23) AUC (rank-based, sample level) for every method that has a
%        continuous score; reported in Steps 26/28 next to FPR and TPR.
%   [v11] (24) CURRENT-THRESHOLD FACTOR chosen in Step 24B: the clean-file
%        diagnosis (Step 25, v10) showed most false alarms came from the
%        BESS current checks (BESS current is mA-level and changes with
%        every BESS dispatch step). Candidate designs now include a factor
%        cfg.designCurFactor on the current thresholds (statistical current
%        channels + common-mode current); the calibration files decide.
%        The false-alarm weight of the design score is raised to
%        cfg.designFAWeight = 0.01 (10 FA/h cost 0.1 detection), so the
%        design selection favours fewer false alarms. Both are design
%        choices made on calibration files only; state them in the paper.
%   [v11] (25) STEP 24C: fast substitution ON/OFF (cfg.mitFast) is chosen on
%        the validation half of the calibration files by the balanced
%        decision-integrity score DII_attack + DII_normal (ties -> OFF).
%   (21) Step 28 also prints the dispatch error (Pcmd RMSE); Part 3
%        clears old cal/cfg so re-running it alone cannot reuse a stale
%        threshold floor.
%
%  [v12] CHANGES vs v11 (marked  % [v12]; every change has an ON/OFF switch
%        in USER SETTINGS; switch them off to reproduce v11). Seeds,
%        splits and metric definitions are UNCHANGED.
%   (26) ANGLE-DERIVED FREQUENCY CHECK (cfg.useAngleFreq). A PMU reports
%        the phasor angle against a reference rotating at nominal
%        frequency, so f = fNom + (dtheta/dt)/(2*pi). The reported BESS.f
%        is compared with the frequency derived from the BESS voltage
%        angles: a single-PMU physics check that needs no peers. It is
%        switched off automatically if the two do not correlate on the
%        clean calibration rows (cfg.angMinCorr). Frozen (held) angle
%        samples are skipped, so packet loss does not create spikes.
%   (27) ANGLE-AWARE ATTACKER (cfg.attackAngleConsistent). If true, every
%        attack that changes BESS.f also rotates ALL BESS angles by
%        2*pi*cumsum(delta f)*Ts, so check (26) cannot catch it for free.
%        Report the main results with false AND true.
%   (28) CURRENT-UNBALANCE CHECK (cfg.useCurUnbalance): (max-min)/mean of
%        the three phase currents around a causal baseline. Catches
%        single-phase current attacks that the common-mode check averages
%        away. Uses the current-threshold factor of Step 24B.
%   (29) LEAKY TWO-SIDED CUSUM for the sustained-bias check
%        (cfg.biasMethod = 'cusum' | 'movmean'). Allowance cfg.cusumK;
%        the leak cfg.cusumLeak bounds the memory, so the statistic falls
%        quickly after an attack ends. Thresholds from clean rows.
%   (30) GATED BASELINE (cfg.useGatedBaseline). Second detector pass in
%        which rows with raw evidence in pass 1 are left out of the causal
%        medians and cross-PMU offsets, so long/gradual attacks cannot drag
%        the baseline. A gate never lasts longer than cfg.gateMaxSec, so
%        real operating-point steps are re-learned. The related-paper
%        baselines keep the UNGATED residuals (fair comparison).
%   (31) COORDINATED ATTACK (cfg.useCoordinatedAttack): BESS f/V and
%        cfg.coordNPeers peer PMUs are biased together (robustness run).
%   (32) STEP 28B: paired Wilcoxon signed-rank test (exact for n <= 15)
%        and bootstrap 95 % CI, Proposed vs every other method, paired per
%        file x seed; decision integrity secured vs no defense. No toolbox.
%   (33) Step 33 consistency: the simulated plant frequency change also
%        rotates the BESS angles; the nuisance ratio uses the effective
%        (current-factor and disturbance-factor) thresholds.
%
%  [v13] CHANGES vs v12 (marked  % [v13]; every change has a switch in
%        USER SETTINGS). Goal: Precision, Recall, F1 AND event detection
%        rate all high at the same time. Seeds, splits, attack generation
%        and attack magnitudes are UNCHANGED.
%   (34) SAMPLE-LEVEL TOLERANCE ZONE (cfg.sampleTolAfter). Rows in the
%        first cfg.sampleTolAfter rows AFTER an attack ends are not scored
%        at sample level (neither TP nor FP). This is the same tolerance
%        the event-level and false-alarm metrics already use
%        (cfg.eventTolAfter, yDil); in v12 the unavoidable alarm tail
%        after an attack (persistence window, rolling RMS, CUSUM decay)
%        was counted as false positives. State it in the paper; 0 = v12.
%   (35) CUSUM TAIL CUT (cfg.cusumGateWin). The leaky CUSUM flag needs
%        the recent residual (causal mean over cfg.cusumGateWin rows) to
%        still push in the same direction by more than cfg.cusumK, so the
%        bias flag drops within a few rows after an attack ends instead of
%        decaying for ~50-100 rows. Thresholds use the same statistic.
%   (36) COMMON-MODE VOLTAGE ENERGY CHECK (cfg.useVoltCM, cfg.vCMwin):
%        same idea as the v8 current check, for the three voltage phases
%        (catches small voltage-group biases and voltage bursts). The
%        current window cfg.iCMwin is raised 10 -> 40 rows so an
%        oscillating burst with period up to 40 rows gives a steady level.
%   (37) BALANCED DESIGN OBJECTIVE (cfg.designObjective = 'balanced'):
%        Step 24B selects fusion, current factor and operating point by
%        J = min(EventDetectionRate, Precision, Recall) on the calibration
%        files only (v12: J = detection - w * FA/h). Threshold-scale grid
%        gets 1.5 added.
%
%  [v14] CHANGE vs v13 (marked  % [v14]; switch cfg.useAdaptiveScale).
%   (38) ADAPTIVE NOISE SCALE for the BESS current and voltage channels.
%        v13 normalised every residual by ONE noise scale taken from the
%        first cfg.calibRows rows of the file (BESS mostly idle, mA-level
%        current). When the BESS later dispatches, the current is up to
%        ~1000x larger and much noisier, so (a) clean files raised
%        alarms for long stretches (Step 25: 94 % of false-alarm samples
%        from the current checks; file 6012 alarm rate 46 %) and (b) the
%        calibrated thresholds became so large (z ~ 200) that current-only
%        attacks were found in 7 % of cases. PMU magnitude error is
%        relative (TVE), so the noise level follows the operating point.
%        Now each I/V residual is divided by a CAUSAL rolling robust scale
%        (1.4826 x rolling MAD over the last cfg.adaptWin rows), floored at
%        cfg.adaptMinFrac x the commissioning scale. Rows gated in pass 2
%        (suspected attack) are left out of the rolling scale, so an
%        attack cannot inflate it. Thresholds are calibrated on the same
%        adaptive statistic. Attacks, seeds, splits and metrics UNCHANGED;
%        the related-paper baselines keep the v13 fixed-scale residuals.
% =====================================================================

close all;
set(groot, 'defaultFigureVisible', 'off');   % [FIX] no on-screen figures (avoids graphics timeout)
clear cal cfg c3                                                   % [v9] (21)


%% ======================= USER SETTINGS ===============================
cfg.dataFolder  = 'D:\MATLAB CODE\PMU Dataset';
cfg.cleanFolder = fullfile(cfg.dataFolder, 'Step4_Cleaned');   % Step-8 output
cfg.outFolder   = fullfile(cfg.cleanFolder, 'Step24_28_DecisionIntegrity');

cfg.targetSignals = {'BESS.f','BESS.va_m','BESS.vb_m','BESS.vc_m', ...
                     'BESS.ia_m','BESS.ib_m','BESS.ic_m'};

% Peer PMUs (only those with >= 50% valid data are used automatically)
cfg.peerFreq = {'Hydro2Unit1.f','Hydro2Unit2.f','Hydro1_Diesel_Line.f'};
cfg.peerVolt = {'Hydro1_Diesel_Line.va_m','Hydro1_Diesel_Line.vb_m', ...
                'Hydro1_Diesel_Line.vc_m','Hydro2Unit1.va_m', ...
                'Hydro2Unit1.vc_m','Hydro2Unit2.va_m','Hydro2Unit2.vc_m'};

% Calibration/test split.  {} = automatic (odd files -> calibration,
% even files -> test).
cfg.testFileNames = {};

cfg.timeToSeconds = 1;      % factor converting the Time column to seconds

% ---- Detector parameters ----
cfg.W              = 1200;  % causal rolling-baseline length (samples)
cfg.Wcross         = 6000;  % causal window for cross-PMU FREQUENCY offset (samples)
cfg.WcrossV        = 1200;  % [v5] causal window for cross-PMU VOLTAGE offset (10 s)
cfg.calibQuant     = 99.9;  % percentile for thresholds (clean calib data)
cfg.zMin           = 4;     % minimum robust-z threshold
cfg.rocofQuant     = 99.95; % percentile for ROCOF limit
cfg.rocofFactor    = 1.2;   % safety factor on ROCOF limit
cfg.minFlaggedStat = 2;     % statistical rule (re-selected in Step 24B)
cfg.persistK       = 5;     % concern if >= K raw flags ... (re-selected in Step 24B)
cfg.persistM       = 20;    % ... in the last M samples (causal)
cfg.statStrongFactor = 2;   % [v5] single statistical flag counts only above 2 x threshold
cfg.iCMwin         = 40;    % [v8] rolling-RMS window (rows) of the common-mode current check ([v13] 10 -> 40)

% [v5] Row-level peer plausibility
cfg.peerFreqTolHz  = 1.0;        % peer f must be within 1 Hz of BESS f
cfg.peerVoltRange  = [0.5 1.5];  % peer V must be 0.5-1.5 x BESS V

% Calibration and operating-point selection
cfg.calibMode      = 'perFile';  % 'perFile' (recommended) or 'pooled'
cfg.calibRows      = 6000;       % [v5] attack-free commissioning rows per file (50 s)
cfg.selectOperatingPoint = true;
cfg.maxFAperHour   = 10;         % false-alarm limit used to pick the operating point
cfg.opMinFlagGrid  = [1 2 3];
cfg.opPersistGrid  = [5 10 15];
cfg.thrScale       = 1;
cfg.opThrScaleGrid = [1 1.5 2 3 4 6 8 12];   % [v13] 1.5 added
cfg.ohmMinCorr     = 0.3;
cfg.faMergeSec     = 1.0;        % [v5] alarm runs closer than this = one alarm event
cfg.fusionMode     = 'Full';     % [v7] set automatically in Step 24B
cfg.designFusion   = ["Full", "PhysicsOnly"];   % [v7] candidate fusion rules
cfg.designBudget   = [1.5 2 3];  % [v7] candidate alarm budgets (x lowest achievable)
cfg.designFAWeight = 0.01;       % [v11] score J = detection - 0.01 x FA/h (10 FA/h = 0.1 detection; v7-v10: 0.005)
cfg.designCurFactor = [1 2 3];   % [v11] candidate factors on the current thresholds (24B)
cfg.curThrFactor    = 1;         % [v11] set automatically in Step 24B
cfg.selectMitigation = true;     % [v11] Step 24C: choose cfg.mitFast on calibration files
cfg.mitFastOptions   = [false true];   % [v11] candidates (first = preferred on ties)
cfg.faRelaxFactor  = 2.0;        % [v6.1] if no setting meets maxFAperHour: allow up to 2 x the lowest achievable rate
cfg.thrFloorFrac   = 0.5;        % [v6] per-file threshold >= 0.5 x median calibration-file threshold
cfg.peerSmoothRows = 12;         % [v6] causal smoothing of substituted peer values (0.1 s)

% ---- [v9] improvements (set to false / 1 to reproduce v8) ----
cfg.useBiasCheck   = true;  % (18) sustained-bias check on cross-PMU residuals
cfg.biasWin        = 30;    % (18) moving-average length (rows, 0.25 s at 120 fps)
cfg.distThrFactor  = 2;     % (19) cross-PMU threshold factor during peer disturbance (1 = off)
cfg.distHoldSec    = 1.0;   % (19) keep the raised threshold this long after it
cfg.mitClamp       = true;  % (20a) bound BESS f/V to peer estimate +/- threshold
cfg.mitFast        = true;  % (20b) substitute on raw evidence, not only on alarm
cfg.mitHoldSec     = 0.25;  % (20b) hold of the fast substitution
cfg.mitWholePMU    = false; % (20c) during a confirmed concern distrust all BESS channels
cfg.intWin         = 60;    % [v10] window (rows) of the integral-detector baseline (0.5 s)

% ---- [v12] improvements (false / 'movmean' reproduces v11) ----
cfg.useAngleFreq          = true;    % (26) angle-derived frequency check
cfg.angSmoothRows         = 6;       % (26) causal smoothing of angle-derived f (rows)
cfg.angMinCorr            = 0.3;     % (26) min |corr| on calibration rows, else check disabled
cfg.attackAngleConsistent = false;   % (27) angle-aware attacker: run again with true
cfg.useCurUnbalance       = true;    % (28) three-phase current-unbalance check
cfg.biasMethod            = 'cusum'; % (29) 'cusum' or 'movmean' (v9-v11)
cfg.cusumK                = 0.5;     % (29) CUSUM allowance (noise units)
cfg.cusumLeak             = 0.98;    % (29) leak per row (memory ~ 1/(1-leak) rows)
cfg.useGatedBaseline      = true;    % (30) gated causal baseline (second pass)
cfg.gateMaxSec            = 3.0;     % (30) longest gate (s)
cfg.useCoordinatedAttack  = false;   % (31) robustness run: set true
cfg.coordNPeers           = 1;       % (31) peer PMUs corrupted together with BESS
cfg.nBoot                 = 2000;    % (32) bootstrap resamples

% ---- [v13] balanced Precision / Recall / F1 / EDR (0 / false / 'detection' = v12) ----
cfg.sampleTolAfter        = 50;      % (34) rows after attack end not scored at sample level (= eventTolAfter)
cfg.cusumGateWin          = 10;      % (35) CUSUM flag needs recent residual support (rows)
cfg.useVoltCM             = true;    % (36) common-mode voltage energy check
cfg.vCMwin                = 40;      % (36) rolling-RMS window (rows)
cfg.designObjective       = 'balanced';  % (37) 'balanced' | 'detection'

% ---- [v14] adaptive noise scale (false reproduces v13) ----
cfg.useAdaptiveScale      = true;    % (38) causal rolling robust scale for I/V residuals
cfg.adaptGroups           = 'IV';    % (38) 'I', 'V' or 'IV'
cfg.adaptWin              = 1200;    % (38) rolling window (rows, 10 s)
cfg.adaptMinFrac          = 0.5;     % (38) scale >= 0.5 x commissioning scale

cfg.replaySignals  = {'BESS.f','BESS.va_m','BESS.ia_m'};
cfg.replayM        = 40;    % [v6] matching window (samples, 0.33 s)
cfg.replayLagMin   = 50;    % replay search range (samples); lag is UNKNOWN
cfg.replayLagMax   = 3000;
cfg.replayTol      = 0.5;   % match tolerance on differences (noise units)
cfg.replayMinAct   = 0.5;   % [v5] activity of differences (noise units)
cfg.replayMinActCount = 3;  % [v6] ALL replay signals must be active

% ---- Synthetic attacks (used ONLY for evaluation) ----
cfg.nSeeds           = 5;
cfg.nAttacksPerRun   = 8;
cfg.attackLenRange   = [100 300];   % samples
cfg.magLevels        = [1 2 3 5];   % x attack scale (see cfg.attackScale)
cfg.attackScale      = 'global';    % [v8] 'global' (v7, pooled robust scale) | 'local' (per-file noise)
cfg.replayNoiseLocal = 0.1;         % replay noise (local-noise units)
cfg.eventTolAfter    = 50;          % samples allowed after attack end

% ---- Decision layer (ASSUMED operating rules: report them in paper) ----
cfg.deadbandHz    = 0.036;
cfg.droopFullHz   = 0.5;
cfg.voltLimitPU   = 0.05;
cfg.currentMargin = 1.05;

if ~exist(cfg.outFolder, 'dir'), mkdir(cfg.outFolder); end

methodNames = ["Proposed_Full", "Ablation_StatOnly", ...
               "Ablation_PhysicsOnly", "Baseline_GlobalZ_Step16", ...
               "Baseline_ChiSquare", "Baseline_Integral"];          % [v10]

%% =====================================================================
%  STEP 24: CALIBRATION / TEST SPLIT AND THRESHOLD CALIBRATION
%% =====================================================================
fprintf('\n===== STEP 24: CALIBRATION =====\n');

files = dir(fullfile(cfg.cleanFolder, 'sigId-*-PMU_cleaned.csv'));
assert(~isempty(files), 'No cleaned files found. Run Step-8 first.');
[~, ord] = sort({files.name});
files = files(ord);
nF = numel(files);
assert(nF >= 2, 'At least 2 cleaned files are needed for a calibration/test split.');

if isempty(cfg.testFileNames)
    isTest = false(nF,1);
    isTest(2:2:end) = true;
else
    isTest = ismember({files.name}', cfg.testFileNames);
end
assert(any(isTest) && any(~isTest), ...
    'Calibration and test sets must both be non-empty.');

calFiles  = files(~isTest);
testFiles = files(isTest);
fprintf('Calibration files: %d | Test files: %d\n', numel(calFiles), numel(testFiles));
fprintf('  CAL : %s\n', strjoin({calFiles.name}, ', '));
fprintf('  TEST: %s\n', strjoin({testFiles.name}, ', '));

% ---- Pass 1: load, sampling interval, peer availability ----
nC = numel(calFiles);
Tcal = cell(nC,1);
TsList = nan(nC,1);
peerAll = [cfg.peerFreq, cfg.peerVolt];
peerFinite = zeros(1, numel(peerAll));
totalRows = 0;

for c = 1:nC
    Tcal{c} = readPMU(fullfile(cfg.cleanFolder, calFiles(c).name));
    TsList(c) = estimateTs(Tcal{c});
    for p = 1:numel(peerAll)
        peerFinite(p) = peerFinite(p) + sum(isfinite(getCol(Tcal{c}, peerAll{p})));
    end
    totalRows = totalRows + height(Tcal{c});
end

cal.sig = cfg.targetSignals(ismember(cfg.targetSignals, ...
    Tcal{1}.Properties.VariableNames));
assert(any(strcmp(cal.sig, 'BESS.f')), 'BESS.f is required.');
cal.idxF      = find(strcmp(cal.sig, 'BESS.f'));
cal.idxV      = find(ismember(cal.sig, {'BESS.va_m','BESS.vb_m','BESS.vc_m'}));
cal.idxI      = find(ismember(cal.sig, {'BESS.ia_m','BESS.ib_m','BESS.ic_m'}));
cal.replayIdx = find(ismember(cal.sig, cfg.replaySignals));
nS = numel(cal.sig);

cal.Ts = median(TsList, 'omitnan') * cfg.timeToSeconds;
if ~(isfinite(cal.Ts) && cal.Ts > 0)
    cal.Ts = 1;
    warning('Sampling interval could not be estimated; Ts = 1 s assumed.');
end
cfg.faMergeRows = max(0, round(cfg.faMergeSec / cal.Ts));   % [v5]

peerOK = peerFinite / max(totalRows,1) >= 0.5;
nPF = numel(cfg.peerFreq);
cal.peerFreq  = cfg.peerFreq(peerOK(1:nPF));
cal.peerVolt  = cfg.peerVolt(peerOK(nPF+1:end));

% Exclude offline peer units (near-zero voltage or frequency far from BESS)
refF = []; refVv = [];
for c = 1:nC
    Xr = loadSignals(Tcal{c}, cal.sig);
    refF  = [refF; Xr(:, cal.idxF)];                  %#ok<AGROW>
    refVv = [refVv; reshape(Xr(:, cal.idxV), [], 1)]; %#ok<AGROW>
end
refF = median(refF, 'omitnan');
refVv = median(refVv, 'omitnan');

keepF = true(1, numel(cal.peerFreq));
for p = 1:numel(cal.peerFreq)
    pv = [];
    for c = 1:nC, pv = [pv; getCol(Tcal{c}, cal.peerFreq{p})]; end %#ok<AGROW>
    keepF(p) = abs(median(pv, 'omitnan') - refF) < 1;
end

keepV = true(1, numel(cal.peerVolt));
for p = 1:numel(cal.peerVolt)
    pv = [];
    for c = 1:nC, pv = [pv; getCol(Tcal{c}, cal.peerVolt{p})]; end %#ok<AGROW>
    keepV(p) = median(pv, 'omitnan') > 0.5 * refVv;
end

cal.peerFreq  = cal.peerFreq(keepF);
cal.peerVolt  = cal.peerVolt(keepV);
cal.peerNames = [cal.peerFreq, cal.peerVolt];

% [v12] (26) BESS angle columns, angle unit, early nominal frequency
[dminE, kNomE] = min(abs([50 60] - refF));
if dminE < 1, cal.fNom = 50 + 10*(kNomE-1); else, cal.fNom = refF; end
allNames0 = Tcal{1}.Properties.VariableNames;
lowNames0 = lower(allNames0);
cal.angAllCols = allNames0(startsWith(lowNames0, 'bess.') & ...
    endsWith(lowNames0, {'.va_a','.vb_a','.vc_a','.ia_a','.ib_a','.ic_a'}));
cal.angCols  = allNames0(ismember(lowNames0, {'bess.va_a','bess.vb_a','bess.vc_a'}));
cal.angToRad = angleUnitFactor(Tcal, cal.angAllCols);
cal.angSign  = 1;
cal.angThr   = Inf;  cal.angResScale = NaN;
cal.cufThr   = Inf;
cal.crossResScale = NaN;  cal.vResScale = NaN;
if ~cfgGet(cfg, 'useAngleFreq', false), cal.angCols = {}; end

% ---- Pass 2: pooled residuals from clean calibration data ----
pool.res = cell(1,nS);  pool.raw = cell(1,nS);
pool.cross = []; pool.rocof = []; pool.vuf = [];
pool.f = []; pool.V = []; pool.I = [];
pool.peer = cell(1, numel(cal.peerNames));
pool.vRaw = []; pool.iRes = [];
pool.fHP = []; pool.aHP = []; pool.angP = []; pool.angN = []; pool.cuf = [];   % [v12]
cal.ohmB = 0;
cal.peerScale = nan(1, numel(cal.peerNames));
cal.peerThr   = nan(1, numel(cal.peerNames));

for c = 1:nC
    T = Tcal{c};
    X = loadSignals(T, cal.sig);
    cF = filterPeers(T, cal, cfg);   % drop peers offline in this file

    for j = 1:nS
        pool.raw{j} = [pool.raw{j}; X(:,j)];
        pool.res{j} = [pool.res{j}; X(:,j) - causalMedian(X(:,j), cfg.W)];
    end

    fB  = X(:, cal.idxF);
    vBc = rowMean(X(:, cal.idxV));                  % [v5]
    pool.f     = [pool.f; fB];
    pool.rocof = [pool.rocof; [NaN; diff(fB)] / cal.Ts];

    [~, ~, crossRes] = crossFreqResidual(T, fB, cF, cfg);
    pool.cross = [pool.cross; crossRes];

    [~, ~, ~, iRes, vRaw] = crossVoltResidual(T, X, cF, cfg);
    pool.vRaw = [pool.vRaw; vRaw];
    pool.iRes = [pool.iRes; iRes];

    V3  = X(:, cal.idxV);
    vuf = vufCalc(V3);
    pool.vuf = [pool.vuf; vuf - causalMedian(vuf, cfg.W)];

    if ~isempty(cal.angCols)                                       % [v12] (26)
        cP = cF;  cP.angSign = 1;   fAp = angleFreq(T, cP, cfg);
        cP.angSign = -1;            fAn = angleFreq(T, cP, cfg);
        pool.fHP  = [pool.fHP;  fB  - causalMedian(fB,  cfg.W)];
        pool.aHP  = [pool.aHP;  fAp - causalMedian(fAp, cfg.W)];
        pool.angP = [pool.angP; angleResidual(fB, fAp, cfg)];
        pool.angN = [pool.angN; angleResidual(fB, fAn, cfg)];
    end
    if cfgGet(cfg, 'useCurUnbalance', false) && numel(cal.idxI) >= 2   % [v12] (28)
        cuf = vufCalc(X(:, cal.idxI));
        pool.cuf = [pool.cuf; cuf - causalMedian(cuf, cfg.W)];
    end
    pool.V   = [pool.V; rowMean(V3)];
    pool.I   = [pool.I; rowMax(X(:, cal.idxI))];

    for p = 1:numel(cal.peerNames)
        if ~ismember(cal.peerNames{p}, cF.peerNames), continue; end
        x = maskPeerCol(getCol(T, cal.peerNames{p}), cal.peerNames{p}, cF, fB, vBc, cfg); % [v5]
        pool.peer{p} = [pool.peer{p}; x - causalMedian(x, cfg.W)];
    end
end

% ---- Thresholds ----
cal.globalScale = nan(1,nS);
cal.localScale  = nan(1,nS);
cal.zThr        = nan(1,nS);

for j = 1:nS
    cal.globalScale(j) = robustScaleFn(pool.raw{j});   % used only to size attacks
    cal.localScale(j)  = robustScaleFn(pool.res{j});   % local noise around baseline
    z = pool.res{j} / cal.localScale(j);
    cal.zThr(j) = max(cfg.zMin, prctileNoTbx(abs(z), cfg.calibQuant));
end

cal.crossThr  = thresholdFrom(pool.cross,  cfg, Inf);

[cal.ohmB, ohmCorr] = fitOhm(pool.vRaw, pool.iRes, cfg);
cal.crossVThr = thresholdFrom(pool.vRaw - cal.ohmB * pool.iRes, cfg, Inf);
cal.crossResScale = robustScaleFn(pool.cross);                       % [v12] (29)
cal.vResScale     = robustScaleFn(pool.vRaw - cal.ohmB * pool.iRes);
fprintf('Ohm''s-law term: b = %.6g (corr = %.3f)\n', cal.ohmB, ohmCorr);
if cal.ohmB == 0
    disp('  -> Ohm term not used: cross-PMU voltage check is a plain BESS-vs-peer comparison.');
end
if ~isfinite(cal.crossThr)
    warning('No peer frequency available: cross-PMU frequency check disabled.');
end
if ~isfinite(cal.crossVThr)
    warning('No peer voltage available: cross-PMU voltage check disabled.');
end

cal.rocofThr = max(cfg.zMin * robustScaleFn(pool.rocof), ...
                   cfg.rocofFactor * prctileNoTbx(abs(pool.rocof), cfg.rocofQuant));
cal.vufThr   = max(cfg.zMin * robustScaleFn(pool.vuf), ...
                   prctileNoTbx(abs(pool.vuf), cfg.calibQuant));

% [v12] (26) Angle-derived frequency check: kept only if it tracks BESS.f
if ~isempty(cal.angCols)
    k0 = isfinite(pool.fHP) & isfinite(pool.aHP);
    angCorr = 0;
    if nnz(k0) > 50 && std(pool.fHP(k0)) > 0 && std(pool.aHP(k0)) > 0
        cc = corrcoef(pool.fHP(k0), pool.aHP(k0));
        angCorr = cc(1,2);
    end
    fprintf('Angle-derived vs reported BESS f: corr = %.3f (angle unit factor %.4g)\n', ...
        angCorr, cal.angToRad);
    if abs(angCorr) >= cfg.angMinCorr
        if angCorr < 0
            cal.angSign = -1;  angPool = pool.angN;
        else
            cal.angSign = 1;   angPool = pool.angP;
        end
        cal.angThr = thresholdFrom(angPool, cfg, Inf);
        cal.angResScale = robustScaleFn(angPool);
    else
        disp('  -> angle-derived frequency check DISABLED (angles do not track BESS.f).');
        cal.angCols = {};
    end
end
% [v12] (28) Current-unbalance threshold (pooled; fallback for per-file mode)
if ~isempty(pool.cuf)
    cal.cufThr = thresholdFrom(pool.cuf, cfg, Inf);
end

nP = numel(cal.peerNames);
for p = 1:nP
    if nnz(isfinite(pool.peer{p})) < 10, continue; end
    cal.peerScale(p) = robustScaleFn(pool.peer{p});
    cal.peerThr(p)   = max(cfg.zMin, ...
        prctileNoTbx(abs(pool.peer{p} / cal.peerScale(p)), cfg.calibQuant));
end

% [v8] Common-mode current threshold (pooled; fallback for per-file mode)
cal.iCMThr = Inf;
if ~isempty(cal.idxI)
    Zp = nan(numel(pool.res{1}), nS);
    for j = cal.idxI(:)'
        Zp(:,j) = pool.res{j} / cal.localScale(j);
    end
    cal.iCMThr = thresholdFrom(currentCM(Zp, cal, cfg), cfg, Inf);
    clear Zp
end
% [v13] (36) Common-mode voltage threshold (pooled; fallback for per-file mode)
cal.vCMThr = Inf;
if cfgGet(cfg, 'useVoltCM', false) && ~isempty(cal.idxV)
    Zp = nan(numel(pool.res{1}), nS);
    for j = cal.idxV(:)'
        Zp(:,j) = pool.res{j} / cal.localScale(j);
    end
    cal.vCMThr = thresholdFrom(voltageCM(Zp, cal, cfg), cfg, Inf);
    clear Zp
end

% ---- Nominal values for the decision layer ----
fmed = median(pool.f, 'omitnan');
[dmin, kNom] = min(abs([50 60] - fmed));
if dmin < 1
    cal.fNom = 50 + 10*(kNom-1);
else
    cal.fNom = fmed;
    warning('Median frequency %.4f Hz is not near 50/60 Hz; median used.', fmed);
end
cal.Vnom   = median(pool.V, 'omitnan');
cal.Ilimit = cfg.currentMargin * prctileNoTbx(pool.I, cfg.calibQuant);
clear pool

ThrTable = table(string(cal.sig(:)), cal.globalScale(:), cal.localScale(:), ...
    cal.zThr(:), 'VariableNames', ...
    {'Signal','GlobalScale','LocalNoiseScale','RobustZThreshold'});
disp('Pooled thresholds (fallback only; per-file thresholds are used in perFile mode):');
disp(ThrTable);

fprintf('Ts = %.6g s | fNom = %.4g Hz | Vnom = %.6g | Ilimit = %.6g\n', ...
    cal.Ts, cal.fNom, cal.Vnom, cal.Ilimit);
fprintf('Cross-PMU f thr = %.6g Hz | Cross-PMU V thr = %.6g | ROCOF thr = %.6g Hz/s | VUF thr = %.6g\n', ...
    cal.crossThr, cal.crossVThr, cal.rocofThr, cal.vufThr);
fprintf('Common-mode current thr (pooled) = %.4g noise units\n', cal.iCMThr);   % [v8]
fprintf('Common-mode voltage thr (pooled) = %.4g noise units\n', cal.vCMThr);   % [v13]
fprintf('Angle-derived f thr = %.4g Hz | current-unbalance thr = %.4g | bias method = %s | gated baseline = %d\n', ...
    cal.angThr, cal.cufThr, cfg.biasMethod, cfg.useGatedBaseline);          % [v12]
fprintf('Calibration mode: %s (per-file rows 1-%d)\n', cfg.calibMode, cfg.calibRows);
fprintf('Peer signals used: %s\n', strjoin(cal.peerNames, ', '));
fprintf('False alarms counted as alarm events (runs merged if gap < %.2f s = %d rows)\n', ...
    cfg.faMergeSec, cfg.faMergeRows);
fprintf('Attack magnitude unit: %s scale\n', cfg.attackScale);                 % [v8]
fprintf('Adaptive I/V noise scale: %d (groups %s, window %d rows, floor %.2f x)\n', ...
    cfgGet(cfg, 'useAdaptiveScale', false), cfgGet(cfg, 'adaptGroups', 'IV'), ...
    cfgGet(cfg, 'adaptWin', 1200), cfgGet(cfg, 'adaptMinFrac', 0.5));      % [v14]

writetable(ThrTable, fullfile(cfg.outFolder, 'Step24_SignalThresholds.csv'));

% [v6] Threshold floor = cfg.thrFloorFrac x MEDIAN per-file threshold of
%      the calibration files (absolute units). Calibration files only.
fl.z = nan(nC, nS); fl.cross = nan(nC,1); fl.crossV = nan(nC,1);
fl.rocof = nan(nC,1); fl.vuf = nan(nC,1); fl.iCM = nan(nC,1);       % [v8]
fl.biasF = nan(nC,1); fl.biasV = nan(nC,1);                         % [v9]
fl.ang = nan(nC,1); fl.cuf = nan(nC,1);                             % [v12]
fl.vCM = nan(nC,1);                                                 % [v13]
cal.biasFThr = Inf; cal.biasVThr = Inf;                             % [v9] set below
for c = 1:nC
    cF0 = fileCalibration(Tcal{c}, cal, cfg);     % cal has no floor yet
    fl.z(c,:)     = cF0.zThr .* cF0.localScale;
    fl.cross(c)   = cF0.crossThr;
    fl.crossV(c)  = cF0.crossVThr;
    fl.rocof(c)   = cF0.rocofThr;
    fl.vuf(c)     = cF0.vufThr;
    fl.iCM(c)     = cF0.iCMThr;                                     % [v8]
    [fl.biasF(c), fl.biasV(c)] = biasThresholds(Tcal{c}, cF0, cfg); % [v9]
    fl.ang(c) = cF0.angThr;  fl.cuf(c) = cF0.cufThr;                % [v12]
    fl.vCM(c) = cF0.vCMThr;                                         % [v13]
end
medF = @(v) median(v(isfinite(v)));
cal.floor.zAbs   = cfg.thrFloorFrac * arrayfun(@(j) medF(fl.z(:,j)), 1:nS);
cal.floor.cross  = cfg.thrFloorFrac * medF(fl.cross);
cal.floor.crossV = cfg.thrFloorFrac * medF(fl.crossV);
cal.floor.rocof  = cfg.thrFloorFrac * medF(fl.rocof);
cal.floor.vuf    = cfg.thrFloorFrac * medF(fl.vuf);
cal.floor.iCM    = cfg.thrFloorFrac * medF(fl.iCM);                 % [v8]
cal.floor.ang    = cfg.thrFloorFrac * medF(fl.ang);                 % [v12]
cal.floor.cuf    = cfg.thrFloorFrac * medF(fl.cuf);                 % [v12]
cal.floor.vCM    = cfg.thrFloorFrac * medF(fl.vCM);                 % [v13]
% [v9] Sustained-bias thresholds: pooled value = median calibration-file value
cal.biasFThr = medF(fl.biasF);  if ~isfinite(cal.biasFThr), cal.biasFThr = Inf; end
cal.biasVThr = medF(fl.biasV);  if ~isfinite(cal.biasVThr), cal.biasVThr = Inf; end
cal.floor.biasF  = cfg.thrFloorFrac * cal.biasFThr;
cal.floor.biasV  = cfg.thrFloorFrac * cal.biasVThr;
fprintf('Sustained-bias thr (median of calibration files): f = %.4g Hz | V = %.4g\n', ...
    cal.biasFThr, cal.biasVThr);                                    % [v9]
clear fl cF0
fprintf('Threshold floor (%.2f x median calibration-file threshold) computed.\n', ...
    cfg.thrFloorFrac);

disp('STEP 24 COMPLETED.');

%% =====================================================================
%  STEP 24B: [v7] DESIGN + OPERATING-POINT SELECTION (calibration files only)
%% =====================================================================
if cfg.selectOperatingPoint
    fprintf('\n===== STEP 24B: DESIGN + OPERATING-POINT SELECTION (calibration files) =====\n');

    [gM, gK, gL] = ndgrid(cfg.opMinFlagGrid, cfg.opPersistGrid, cfg.opThrScaleGrid);
    gM = gM(:); gK = gK(:); gL = gL(:); nG = numel(gM);
    % [v11] candidate designs = fusion rule x current-threshold factor
    fusList = strings(0,1); curList = zeros(0,1);
    for f0 = string(cfg.designFusion)
        if f0 == "PhysicsOnly"
            cfs = 1;                         % current factor only acts on the statistical layer
        else
            cfs = cfg.designCurFactor;
        end
        for c0 = cfs
            fusList(end+1,1) = f0; curList(end+1,1) = c0; %#ok<AGROW>
        end
    end
    nD = numel(fusList);

    % Per-file counts for every (setting, fusion) pair
    cDet = zeros(nC, nG, nD);  cFA = zeros(nC, nG, nD);
    cTP = zeros(nC, nG, nD); cFP = zeros(nC, nG, nD); cFN = zeros(nC, nG, nD);   % [v13]
    tolS = cfgGet(cfg, 'sampleTolAfter', 0);                         % [v13] (34)
    cEv  = zeros(nC, 1);       cHrs = zeros(nC, 1);

    for c = 1:nC
        T = Tcal{c};
        calF = fileCalibration(T, cal, cfg);
        [Ta, GT] = makeAttacks(T, calF, cfg, 500000 + c);
        if isempty(GT.events), continue; end
        fprintf('  %s\n', calFiles(c).name);

        y = GT.sample.AttackLabel == 1;
        ev = (1:height(Ta))' > cfg.calibRows;
        det = runDetector(Ta, calF, cfg);
        yDil = dilateAfter(y, cfg.eventTolAfter);
        smB  = scoreMask(y, ev, tolS);                               % [v13] (34)
        cEv(c)  = height(GT.events);
        cHrs(c) = sum(~y & ev) * cal.Ts / 3600;

        for d = 1:nD
            det.fusionMode = char(fusList(d));
            det.curFac     = curList(d);                             % [v11]
            for g = 1:nG
                pr = fuseFlags(det, gM(g), gK(g), cfg.persistM, gL(g));
                pr(~ev) = false;
                dtc = eventDetection(GT.events, pr, cfg.eventTolAfter);
                cDet(c,g,d) = sum(dtc);
                cFA(c,g,d)  = countRuns(pr & ~yDil & ev, cfg.faMergeRows);
                cTP(c,g,d)  = sum(pr & y & smB);                     % [v13]
                cFP(c,g,d)  = sum(pr & ~y & smB);
                cFN(c,g,d)  = sum(~pr & y & smB);
            end
        end
    end

    useF   = cEv > 0;
    isValC = false(nC,1); isValC(2:2:end) = true;      % fixed split by file order
    selTun = useF & ~isValC;
    selVal = useF &  isValC;
    fprintf('Design selection: %d tuning files | %d validation files\n', ...
        nnz(selTun), nnz(selVal));

    % ---- Candidate designs: tune on tuning half, score on validation half ----
    % [v13] (37) 'balanced': J = min(EventDetectionRate, Precision, Recall)
    balanced = strcmpi(cfgGet(cfg, 'designObjective', 'detection'), 'balanced');
    if balanced, budList = cfg.designBudget(1); else, budList = cfg.designBudget; end
    dRows = {};
    bestJ = -Inf; bestD = 1; bestB = budList(1);
    for d = 1:nD
        [rT, fT] = opStats(cDet, cFA, cEv, cHrs, selTun, d);
        [rV, fV] = opStats(cDet, cFA, cEv, cHrs, selVal, d);
        [pT, qT] = opStatsPR(cTP, cFP, cFN, selTun, d);              % [v13]
        [pV, qV] = opStatsPR(cTP, cFP, cFN, selVal, d);
        for b = 1:numel(budList)
            if balanced
                g = pickBalanced(rT, pT, qT, fT, cfg.maxFAperHour);
                J = min([rV(g), pV(g), qV(g)]);
            else
                g = pickOperatingPoint(rT, fT, cfg.maxFAperHour, budList(b));
                J = rV(g) - cfg.designFAWeight * fV(g);
            end
            dRows(end+1,:) = {fusList(d), curList(d), budList(b), gL(g), gM(g), gK(g), ...
                rT(g), fT(g), pT(g), qT(g), rV(g), fV(g), pV(g), qV(g), J}; %#ok<SAGROW>
            if J > bestJ + 1e-9
                bestJ = J; bestD = d; bestB = budList(b);
            end
        end
    end
    DesignTable = cell2table(dRows, 'VariableNames', {'Fusion','CurrentThrFactor','AlarmBudget', ...
        'ThresholdScale','MinFlaggedSignals','PersistK','Detection_Tune', ...
        'FAperHour_Tune','Precision_Tune','Recall_Tune','Detection_Val','FAperHour_Val', ...
        'Precision_Val','Recall_Val','Score_Val'});
    DesignTable.Fusion = string(DesignTable.Fusion);
    DesignTable.Selected = DesignTable.Fusion == fusList(bestD) & ...
        DesignTable.CurrentThrFactor == curList(bestD) & ...
        DesignTable.AlarmBudget == bestB;                            % [v11]
    disp('--- Candidate designs (tuned on tuning files, scored on validation files) ---');
    disp(DesignTable);
    writetable(DesignTable, fullfile(cfg.outFolder, 'Step24B_DesignSelection.csv'));
    if numel(unique(round(DesignTable.Score_Val, 9))) == 1
        disp(['Note: all candidate designs scored the same; the first one is kept ' ...
              '(report that the candidates were indistinguishable).']);   % [v8]
    end

    cfg.fusionMode    = char(fusList(bestD));
    cfg.curThrFactor  = curList(bestD);                              % [v11]
    cfg.faRelaxFactor = bestB;
    fprintf(['Selected design: fusion = %s | current thr factor = %g | alarm budget = %.1f x lowest | ' ...
        'validation score J = %.4f\n'], cfg.fusionMode, cfg.curThrFactor, cfg.faRelaxFactor, bestJ);

    % ---- Final operating point of the selected design on ALL calibration files ----
    [opRate, opFAh] = opStats(cDet, cFA, cEv, cHrs, useF, bestD);
    [opPrec, opRec] = opStatsPR(cTP, cFP, cFN, useF, bestD);         % [v13]
    opF1 = 2 * opPrec .* opRec ./ max(opPrec + opRec, eps);
    if balanced
        [best, ok] = pickBalanced(opRate, opPrec, opRec, opFAh, cfg.maxFAperHour);
    else
        [best, ok] = pickOperatingPoint(opRate, opFAh, cfg.maxFAperHour, cfg.faRelaxFactor);
    end
    if ~any(ok)
        fprintf(['No setting meets %.1f false alarms/hour; best detection with ' ...
            '<= %.1f alarms/hour (%.1f x lowest achievable) used.\n'], ...
            cfg.maxFAperHour, cfg.faRelaxFactor * min(opFAh), cfg.faRelaxFactor);
    end

    cfg.minFlaggedStat = gM(best);
    cfg.persistK = gK(best);
    cfg.thrScale = gL(best);

    Selected = false(nG,1); Selected(best) = true;
    OpTable = table(gL, gM, gK, opRate, opPrec, opRec, opF1, opFAh, ok, Selected, 'VariableNames', ...
        {'ThresholdScale','MinFlaggedSignals','PersistK','EventDetectionRate_Calib', ...
         'Precision_Calib','Recall_Calib','F1_Calib', ...
         'FalseAlarmsPerHour_Calib','MeetsFALimit','Selected'});     % [v13]
    writetable(OpTable, fullfile(cfg.outFolder, 'Step24B_OperatingPoint.csv'));
    fprintf(['Selected: fusion = %s | current thr factor = %g | threshold scale = %g | ' ...
        'min flagged signals = %d | persistence = %d of %d\n'], cfg.fusionMode, ...
        cfg.curThrFactor, cfg.thrScale, cfg.minFlaggedStat, cfg.persistK, cfg.persistM);
    fprintf(['Calibration files at this setting: detection = %.3f | precision = %.3f | ' ...
        'recall = %.3f | F1 = %.3f | false alarms/hour = %.1f\n'], ...
        opRate(best), opPrec(best), opRec(best), opF1(best), opFAh(best));   % [v13]
    disp('Note: "Proposed_Full" in all later tables = this selected design.');
    disp('STEP 24B COMPLETED.');
end

%% =====================================================================
%  STEP 24C: [v11] MITIGATION MODE SELECTION (calibration files only)
%  Fast substitution ON/OFF is chosen by the balanced decision-integrity
%  score DII_attack + DII_normal on the validation half of the
%  calibration files (ties -> first option = OFF).
%% =====================================================================
if cfgGet(cfg, 'selectMitigation', false)
    fprintf('\n===== STEP 24C: MITIGATION MODE SELECTION (calibration files) =====\n');
    mOpts = logical(cfg.mitFastOptions(:))';
    nO = numel(mOpts);
    sAtt = zeros(1, nO); sNor = zeros(1, nO); nUsed = 0;
    calSel = 2:2:nC;
    if isempty(calSel), calSel = 1:nC; end

    for c = calSel
        T = Tcal{c};
        calF = fileCalibration(T, cal, cfg);
        [Ta, GT] = makeAttacks(T, calF, cfg, 600000 + c);
        if isempty(GT.events), continue; end
        fprintf('  %s\n', calFiles(c).name);

        y  = GT.sample.AttackLabel == 1;
        ev = (1:height(Ta))' > cfg.calibRows;
        Xc = loadSignals(T, cal.sig);
        fC = Xc(:, cal.idxF); VC = rowMean(Xc(:, cal.idxV)); IC = rowMax(Xc(:, cal.idxI));
        [~, Sc] = freqDecision(fC, cal, cfg);
        Ac = voltDecision(VC, cal, cfg);
        Kc = tripDecision(IC, cal);

        det = runDetector(Ta, calF, cfg);
        for o = 1:nO
            det.mitFast = mOpts(o);
            [fS, VS, IS] = mitigate(det, calF);
            [~, Ss] = freqDecision(fS, cal, cfg);
            As = voltDecision(VS, cal, cfg);
            Ks = tripDecision(IS, cal);
            for r = 1:2
                if r == 1, rg = y & ev; else, rg = ~y & ev; end
                dii = mean([agree(Ss, Sc, rg & isfinite(Sc)), agree(As, Ac, rg & isfinite(VC)), ...
                            agree(Ks, Kc, rg & isfinite(IC))], 'omitnan');
                if r == 1, sAtt(o) = sAtt(o) + dii; else, sNor(o) = sNor(o) + dii; end
            end
        end
        nUsed = nUsed + 1;
    end

    MitFast = mOpts(:);
    DII_Attack_Calib = sAtt(:) / max(nUsed, 1);
    DII_Normal_Calib = sNor(:) / max(nUsed, 1);
    Score = DII_Attack_Calib + DII_Normal_Calib;
    [~, ob] = max(Score);                       % first option wins ties
    Selected = false(nO, 1); Selected(ob) = true;
    MitTable = table(MitFast, DII_Attack_Calib, DII_Normal_Calib, Score, Selected);
    disp(MitTable);
    writetable(MitTable, fullfile(cfg.outFolder, 'Step24C_MitigationSelection.csv'));
    cfg.mitFast = mOpts(ob);
    fprintf('Selected: fast substitution = %d\n', cfg.mitFast);
    disp('STEP 24C COMPLETED.');
end

clear Tcal
save(fullfile(cfg.outFolder, 'Step24_Calibration.mat'), 'cal', 'cfg');

%% =====================================================================
%  STEP 25: FALSE-ALARM CHECK ON CLEAN TEST FILES (no attacks)
%% =====================================================================
fprintf('\n===== STEP 25: FALSE-ALARM CHECK ON CLEAN TEST FILES =====\n');

r25 = {};
r25f = {};                                         % [v6] per-file diagnosis
faSrc = zeros(1,12); faRows = 0;                   % [v12] [v13] 12 checks
for t = 1:numel(testFiles)
    T = readPMU(fullfile(cfg.cleanFolder, testFiles(t).name));
    fprintf('  %s (%d rows)\n', testFiles(t).name, height(T));

    calF = fileCalibration(T, cal, cfg);
    det  = runDetector(T, calF, cfg);
    [chiC, intC] = paperBaselines(det, cfg);                          % [v10]
    pred = {det.concern, det.statOnly, det.physOnly, globalBaseline(T, calF), ...
            chiC, intC};
    ev = (1:height(T))' > cfg.calibRows;
    hours = sum(ev) * cal.Ts / 3600;

    F = det.flags;
    al = det.concern & ev;
    faRows = faRows + sum(al);
    src = [sum(al & F.rawStat), ...
        sum(al & F.crossFlag), sum(al & F.crossVFlag), sum(al & F.rocofFlag), ...
        sum(al & F.vufFlag), sum(al & F.replayFlag), sum(al & F.iCMFlag), ...
        sum(al & F.biasF), sum(al & F.biasV), ...
        sum(al & F.angFFlag), sum(al & F.cufFlag), sum(al & F.vCMFlag)];   % [v9] [v12] [v13]
    faSrc = faSrc + src;
    r25f(end+1,:) = [{string(testFiles(t).name), ...
        countRuns(al, cfg.faMergeRows) / max(hours,eps), 100*mean(al(ev))}, ...
        num2cell(src / max(sum(al), 1))]; %#ok<AGROW>

    for m = 1:numel(pred)
        pm = pred{m} & ev;
        r25(end+1,:) = {string(testFiles(t).name), methodNames(m), sum(ev), ...
            100*mean(pm(ev)), countRuns(pm, cfg.faMergeRows) / max(hours,eps), ...
            100*mean(det.physicalEvent(ev))}; %#ok<AGROW>
    end
end

R25 = cell2table(r25, 'VariableNames', {'File','Method','Samples', ...
    'AlarmRatePercent','FalseAlarmsPerHour','PhysicalEventPercent'});
R25.File = string(R25.File);
R25.Method = string(R25.Method);

disp(summarizeBy(R25, 'Method', {'AlarmRatePercent','FalseAlarmsPerHour'}));
writetable(R25, fullfile(cfg.outFolder, 'Step25_CleanFalseAlarms.csv'));

% [v5] Per-file false alarms of the proposed method (which files dominate)
P25 = sortrows(R25(R25.Method == "Proposed_Full", {'File','FalseAlarmsPerHour', ...
    'AlarmRatePercent','PhysicalEventPercent'}), 'FalseAlarmsPerHour', 'descend');
disp('Proposed method: false alarms per clean test file (worst first):');
disp(P25);
writetable(P25, fullfile(cfg.outFolder, 'Step25_FalseAlarmsPerFile.csv'));

Feature = ["Statistical (incl. current CM)"; "Cross-PMU frequency"; ...
           "Cross-PMU voltage"; "ROCOF"; "Voltage unbalance"; ...
           "Replay match"; "Common-mode current"; ...
           "Sustained bias (cross-PMU f)"; "Sustained bias (cross-PMU V)"; ...
           "Angle-derived frequency"; "Current unbalance"; ...
           "Common-mode voltage"];                                     % [v9] [v12] [v13]
ShareOfAlarmSamples = (faSrc / max(faRows, 1))';
FASource = table(Feature, ShareOfAlarmSamples);
disp('Which feature was active in alarm samples on clean test files (shares can overlap):');
disp(FASource);
writetable(FASource, fullfile(cfg.outFolder, 'Step25_FalseAlarmSources.csv'));

% [v6] Which check caused the alarms in each clean test file
R25F = cell2table(r25f, 'VariableNames', {'File','FalseAlarmsPerHour', ...
    'AlarmRatePercent','Share_Statistical','Share_CrossF','Share_CrossV', ...
    'Share_ROCOF','Share_VUF','Share_Replay','Share_CurrentCM', ...
    'Share_BiasF','Share_BiasV','Share_AngleF','Share_CurUnbal','Share_VoltCM'});   % [v9] [v12] [v13]
R25F = sortrows(R25F, 'FalseAlarmsPerHour', 'descend');
disp('Per-file diagnosis (share of alarm samples per check, worst files first):');
disp(R25F(1:min(8, height(R25F)), :));
writetable(R25F, fullfile(cfg.outFolder, 'Step25_FalseAlarmDiagnosisPerFile.csv'));
disp('STEP 25 COMPLETED.');

%% =====================================================================
%  STEP 26 + 27: RANDOMIZED ATTACKS, DETECTION AND DECISION INTEGRITY
%% =====================================================================
fprintf('\n===== STEP 26-27: ATTACK DETECTION + DECISION INTEGRITY =====\n');

r26 = {}; e26 = {}; d27 = {};
exampleSaved = false;

for t = 1:numel(testFiles)

    fileName = testFiles(t).name;
    [~, baseName] = fileparts(fileName);
    T = readPMU(fullfile(cfg.cleanFolder, fileName));

    % Clean reference decisions (evaluation only)
    Xc     = loadSignals(T, cal.sig);
    fClean = Xc(:, cal.idxF);
    Vclean = rowMean(Xc(:, cal.idxV));
    Iclean = rowMax(Xc(:, cal.idxI));

    for s = 1:cfg.nSeeds

        seed = 1000*t + s;
        calF = fileCalibration(T, cal, cfg);
        [Ta, GT] = makeAttacks(T, calF, cfg, seed);

        if isempty(GT.events)
            continue;
        end

        fprintf('  %s | seed %d | %d attacks\n', fileName, seed, height(GT.events));
        y = GT.sample.AttackLabel == 1;
        ev = (1:height(Ta))' > cfg.calibRows;

        % ---------------- STEP 26: DETECTION ----------------
        det  = runDetector(Ta, calF, cfg);
        [gC, gS] = globalBaseline(Ta, calF);
        [chiC, intC, chiS, intS] = paperBaselines(det, cfg);         % [v10]
        pred = {det.concern, det.statOnly, det.physOnly, gC, chiC, intC};
        scr  = {proposedScore(det), [], [], gS, chiS, intS};         % [v10] for AUC
        for m = 1:numel(pred), pred{m}(~ev) = false; end

        yDil = dilateAfter(y, cfg.eventTolAfter);
        normHours = sum(~y & ev) * cal.Ts / 3600;

        smS = scoreMask(y, ev, cfgGet(cfg, 'sampleTolAfter', 0));    % [v13] (34)
        for m = 1:numel(pred)
            mt = binMetrics(y(smS), pred{m}(smS));                   % [v13]
            [dtc, dly] = eventDetection(GT.events, pred{m}, cfg.eventTolAfter);
            far = countRuns(pred{m} & ~yDil & ev, cfg.faMergeRows) / max(normHours, eps);
            aucV = NaN;                                              % [v10]
            if ~isempty(scr{m}), aucV = aucScore(y(smS), scr{m}(smS)); end

            r26(end+1,:) = {string(fileName), seed, methodNames(m), ...
                mt.TP, mt.TN, mt.FP, mt.FN, mt.Accuracy, mt.Precision, ...
                mt.Recall, mt.Specificity, mt.F1, mt.FPR, mt.FNR, ...
                mt.BalancedAccuracy, mt.MCC, mean(dtc), ...
                mean(dly(dtc)) * cal.Ts, far, aucV}; %#ok<AGROW>

            for e = 1:height(GT.events)
                e26(end+1,:) = {string(fileName), seed, methodNames(m), ...
                    GT.events.EventID(e), string(GT.events.Type(e)), ...
                    string(GT.events.Target(e)), GT.events.Magnitude(e), ...
                    GT.events.Lag(e), dtc(e), dly(e) * cal.Ts}; %#ok<AGROW>
            end
        end

        % ---------------- STEP 27: DECISION INTEGRITY ----------------
        fAtt = det.fB;
        Vatt = rowMean(det.X(:, cal.idxV));
        Iatt = rowMax(det.X(:, cal.idxI));
        [fSec, Vsec, Isec] = mitigate(det, calF);

        [Pc, Sc] = freqDecision(fClean, cal, cfg);
        [Pa, Sa] = freqDecision(fAtt,   cal, cfg);
        [Ps, Ss] = freqDecision(fSec,   cal, cfg);

        Ac = voltDecision(Vclean, cal, cfg);
        Aa = voltDecision(Vatt,   cal, cfg);
        As = voltDecision(Vsec,   cal, cfg);

        Kc = tripDecision(Iclean, cal);
        Ka = tripDecision(Iatt,   cal);
        Ks = tripDecision(Isec,   cal);

        regions = {y & ev, ~y & ev};
        regionNames = ["Attack", "Normal"];

        for r = 1:2
            mF = regions{r} & isfinite(Pc);
            mV = regions{r} & isfinite(Vclean);
            mI = regions{r} & isfinite(Iclean);

            fNo = agree(Sa, Sc, mF);  fSe = agree(Ss, Sc, mF);
            vNo = agree(Aa, Ac, mV);  vSe = agree(As, Ac, mV);
            iNo = agree(Ka, Kc, mI);  iSe = agree(Ks, Kc, mI);

            d27(end+1,:) = {string(fileName), seed, regionNames(r), ...
                sum(regions{r}), fNo, fSe, ...
                rmseMask(Pa, Pc, mF), rmseMask(Ps, Pc, mF), ...
                vNo, vSe, iNo, iSe, ...
                sum(Sa(mF) ~= Sc(mF)), sum(Ss(mF) ~= Sc(mF)), ...
                mean([fNo vNo iNo], 'omitnan'), ...
                mean([fSe vSe iSe], 'omitnan')}; %#ok<AGROW>
        end

        % ---------------- Example outputs (first scenario) ----------------
        if ~exampleSaved
            writetable(Ta, fullfile(cfg.outFolder, ...
                sprintf('Step26_Attacked_%s_seed%d.csv', baseName, seed)));
            writetable(GT.sample, fullfile(cfg.outFolder, ...
                sprintf('Step26_GroundTruth_%s_seed%d.csv', baseName, seed)));
            writetable(GT.events, fullfile(cfg.outFolder, ...
                sprintf('Step26_AttackEvents_%s_seed%d.csv', baseName, seed)));

            n = (1:height(Ta))';
            fig = figure('Color','w','Position',[80 60 1100 850]);

            subplot(4,1,1);
            plot(n, fClean, 'k'); hold on;
            plot(n, fAtt, 'r'); plot(n, fSec, 'b--'); hold off;
            ylabel('BESS.f (Hz)'); grid on;
            legend('Clean','Attacked','Secured','Location','best');
            title(sprintf('%s | seed %d', baseName, seed), 'Interpreter','none');

            subplot(4,1,2);
            plot(n, Pc, 'k'); hold on;
            plot(n, Pa, 'r'); plot(n, Ps, 'b--'); hold off;
            ylabel('BESS P_{cmd} (pu)'); grid on;
            legend('Clean decision','No defense','Secured','Location','best');

            subplot(4,1,3);
            stairs(n, double(y), 'k'); hold on;
            stairs(n, 1.1*double(det.concern), 'r'); hold off;
            ylim([-0.1 1.3]); grid on;
            legend('Ground truth (eval only)','Integrity concern','Location','best');

            subplot(4,1,4);
            plot(n, det.statCount, 'Color', [0.3 0.3 0.3]);
            ylabel('Flagged signals'); xlabel('Sample'); grid on;

            safeSave(fig, fullfile(cfg.outFolder, ...
                sprintf('Step27_DecisionExample_%s_seed%d.png', baseName, seed)));   % [FIX]
            close(fig);
            exampleSaved = true;
        end
    end
end

if isempty(r26)
    error('No attack scenarios were generated. Test files may be too short.');
end

R26 = cell2table(r26, 'VariableNames', {'File','Seed','Method', ...
    'TP','TN','FP','FN','Accuracy','Precision','Recall','Specificity', ...
    'F1','FPR','FNR','BalancedAccuracy','MCC','EventDetectionRate', ...
    'MeanDelaySec','FalseAlarmsPerHour','AUC'});                      % [v10]
R26.File = string(R26.File);
R26.Method = string(R26.Method);

E26 = cell2table(e26, 'VariableNames', {'File','Seed','Method','EventID', ...
    'Type','Target','Magnitude','Lag','Detected','DelaySec'});
E26.File = string(E26.File);
E26.Method = string(E26.Method);
E26.Type = string(E26.Type);
E26.Target = string(E26.Target);

D27 = cell2table(d27, 'VariableNames', {'File','Seed','Region','Samples', ...
    'FreqDecisionAgree_NoDefense','FreqDecisionAgree_Secured', ...
    'Pcmd_RMSE_NoDefense','Pcmd_RMSE_Secured', ...
    'VoltAlarmAgree_NoDefense','VoltAlarmAgree_Secured', ...
    'TripAgree_NoDefense','TripAgree_Secured', ...
    'WrongFreqActions_NoDefense','WrongFreqActions_Secured', ...
    'DII_NoDefense','DII_Secured'});
D27.File = string(D27.File);
D27.Region = string(D27.Region);

writetable(R26, fullfile(cfg.outFolder, 'Step26_DetectionPerScenario.csv'));
writetable(E26, fullfile(cfg.outFolder, 'Step26_EventLevel.csv'));
writetable(D27, fullfile(cfg.outFolder, 'Step27_DecisionPerScenario.csv'));
disp('STEP 26-27 COMPLETED.');

%% =====================================================================
%  STEP 28: FINAL SUMMARY (mean +/- std over files and seeds, and pooled)
%% =====================================================================
fprintf('\n===== STEP 28: FINAL SUMMARY =====\n');

S_method = summarizeBy(R26, 'Method', {'Precision','Recall','F1','FPR', ...
    'MCC','BalancedAccuracy','EventDetectionRate','MeanDelaySec', ...
    'FalseAlarmsPerHour','AUC'});                                     % [v10]

% [v5] Pooled metrics: sum TP/TN/FP/FN over all scenarios, then one metric.
%      Step 29 uses pooled counts, so compare Step 29 with THIS table.
poolRows = {};
for m = 1:numel(methodNames)
    sel = R26.Method == methodNames(m);
    if ~any(sel), continue; end
    mt = metricsFromCounts(sum(R26.TP(sel)), sum(R26.TN(sel)), ...
                           sum(R26.FP(sel)), sum(R26.FN(sel)));
    poolRows(end+1,:) = {methodNames(m), mt.Precision, mt.Recall, mt.F1, ...
        mt.FPR, mt.MCC, mt.BalancedAccuracy}; %#ok<SAGROW>
end
S_pool = cell2table(poolRows, 'VariableNames', {'Method','Precision_pooled', ...
    'Recall_pooled','F1_pooled','FPR_pooled','MCC_pooled','BalancedAccuracy_pooled'});
S_pool.Method = string(S_pool.Method);

EP = E26(E26.Method == "Proposed_Full", :);
S_type = summarizeBy(EP, 'Type', {'Detected','DelaySec'});
S_mag  = summarizeBy(EP(EP.Type ~= "Replay", :), 'Magnitude', {'Detected','DelaySec'});
S_mag.MagNum = str2double(S_mag.Magnitude);              % [v8] numeric order
S_mag = sortrows(S_mag, 'MagNum');
S_mag.MagNum = [];
S_tgt  = summarizeBy(EP, 'Target', {'Detected','DelaySec'});

decVars = {'FreqDecisionAgree_NoDefense','FreqDecisionAgree_Secured', ...
    'Pcmd_RMSE_NoDefense','Pcmd_RMSE_Secured', ...
    'VoltAlarmAgree_NoDefense','VoltAlarmAgree_Secured', ...
    'TripAgree_NoDefense','TripAgree_Secured', ...
    'WrongFreqActions_NoDefense','WrongFreqActions_Secured', ...
    'DII_NoDefense','DII_Secured'};
S_dec = summarizeBy(D27, 'Region', decVars);

disp('--- Detection by method: mean +/- std over scenarios ---');
disp(S_method);
disp('--- Detection by method: POOLED over all scenarios (compare with Step 29) ---');
disp(S_pool);
disp('--- Proposed method: detection by attack type ---');
disp(S_type);
fprintf('--- Proposed method: detection by attack magnitude (x %s scale) ---\n', cfg.attackScale);
disp(S_mag);
disp('--- Proposed method: detection by attacked signal group ---');
disp(S_tgt);
disp('--- Decision integrity (No defense vs Secured) ---');
disp(S_dec);

PaperTable = S_method(:, {'Method','Precision_mean','Recall_mean','F1_mean', ...
    'FPR_mean','MCC_mean','EventDetectionRate_mean','MeanDelaySec_mean', ...
    'FalseAlarmsPerHour_mean','AUC_mean'});                           % [v10]

writetable(S_method,   fullfile(cfg.outFolder, 'Step28_DetectionByMethod.csv'));
writetable(S_pool,     fullfile(cfg.outFolder, 'Step28_DetectionByMethod_Pooled.csv'));
writetable(S_type,     fullfile(cfg.outFolder, 'Step28_DetectionByAttackType.csv'));
writetable(S_mag,      fullfile(cfg.outFolder, 'Step28_DetectionByMagnitude.csv'));
writetable(S_tgt,      fullfile(cfg.outFolder, 'Step28_DetectionByTarget.csv'));
writetable(S_dec,      fullfile(cfg.outFolder, 'Step28_DecisionIntegritySummary.csv'));
writetable(PaperTable, fullfile(cfg.outFolder, 'Step28_PaperTable.csv'));

pIdx = S_method.Method == "Proposed_Full";
bIdx = S_method.Method == "Baseline_GlobalZ_Step16";
ppIdx = S_pool.Method == "Proposed_Full";
aIdx = S_dec.Region == "Attack";
nIdx = S_dec.Region == "Normal";

fprintf('\n=============== STEP 28 FINAL STATUS ===============\n');
fprintf('Proposed : F1 = %.4f | Recall = %.4f | FPR = %.4f | MCC = %.4f | Delay = %.3f s\n', ...
    S_method.F1_mean(pIdx), S_method.Recall_mean(pIdx), S_method.FPR_mean(pIdx), ...
    S_method.MCC_mean(pIdx), S_method.MeanDelaySec_mean(pIdx));
fprintf('Proposed (pooled): F1 = %.4f | Precision = %.4f | Recall = %.4f | FPR = %.4f\n', ...
    S_pool.F1_pooled(ppIdx), S_pool.Precision_pooled(ppIdx), ...
    S_pool.Recall_pooled(ppIdx), S_pool.FPR_pooled(ppIdx));
fprintf('[v13] Target check (>= 0.90, mean over scenarios): EDR %.3f | Precision %.3f | Recall %.3f | F1 %.3f\n', ...
    S_method.EventDetectionRate_mean(pIdx), S_method.Precision_mean(pIdx), ...
    S_method.Recall_mean(pIdx), S_method.F1_mean(pIdx));
fprintf('Baseline : F1 = %.4f | Recall = %.4f | FPR = %.4f | MCC = %.4f | Delay = %.3f s\n', ...
    S_method.F1_mean(bIdx), S_method.Recall_mean(bIdx), S_method.FPR_mean(bIdx), ...
    S_method.MCC_mean(bIdx), S_method.MeanDelaySec_mean(bIdx));
% [v10] related-paper detectors on the same data, and AUC
for mm = ["Proposed_Full", "Baseline_GlobalZ_Step16", "Baseline_ChiSquare", "Baseline_Integral"]
    k = find(S_method.Method == mm, 1);
    if isempty(k), continue; end
    fprintf('%-24s: F1 = %.4f | Recall(TPR) = %.4f | FPR = %.4f | AUC = %.4f | Event det. = %.3f | FA/h = %.1f\n', ...
        mm, S_method.F1_mean(k), S_method.Recall_mean(k), S_method.FPR_mean(k), ...
        S_method.AUC_mean(k), S_method.EventDetectionRate_mean(k), S_method.FalseAlarmsPerHour_mean(k));
end
fprintf('Decision Integrity Index (attack samples): No defense = %.4f | Secured = %.4f\n', ...
    S_dec.DII_NoDefense_mean(aIdx), S_dec.DII_Secured_mean(aIdx));
fprintf('Decision Integrity Index (normal samples): No defense = %.4f | Secured = %.4f\n', ...
    S_dec.DII_NoDefense_mean(nIdx), S_dec.DII_Secured_mean(nIdx));
fprintf('BESS dispatch agreement (attack samples): No defense = %.4f | Secured = %.4f\n', ...
    S_dec.FreqDecisionAgree_NoDefense_mean(aIdx), S_dec.FreqDecisionAgree_Secured_mean(aIdx));
fprintf('Wrong BESS frequency actions per scenario (attack): %.1f -> %.1f\n', ...
    S_dec.WrongFreqActions_NoDefense_mean(aIdx), S_dec.WrongFreqActions_Secured_mean(aIdx));
fprintf('BESS dispatch error, Pcmd RMSE (attack samples): No defense = %.4f | Secured = %.4f pu\n', ...
    S_dec.Pcmd_RMSE_NoDefense_mean(aIdx), S_dec.Pcmd_RMSE_Secured_mean(aIdx));   % [v9]
fprintf('Results saved in:\n%s\n', cfg.outFolder);
disp(['Note: attacks are synthetic and decision rules are assumed; results ' ...
      'do not by themselves establish real-world attack performance.']);
disp('STEP 28 COMPLETED.');

%% =====================================================================
%  STEP 28B: [v12] (32) STATISTICAL SIGNIFICANCE (paired per file x seed)
%  Positive MeanDiff = Proposed higher. For FalseAlarmsPerHour lower is
%  better, so a NEGATIVE MeanDiff favours the proposed method.
%% =====================================================================
fprintf('\n===== STEP 28B: SIGNIFICANCE TESTS =====\n');
rng(2812, 'twister');
nBoot = cfgGet(cfg, 'nBoot', 2000);
sigVars = {'F1','MCC','EventDetectionRate','FalseAlarmsPerHour','AUC'};
sRows = {};
Pp = R26(R26.Method == "Proposed_Full", :);
keyP = Pp.File + "#" + string(Pp.Seed);
for m = 2:numel(methodNames)
    Bm = R26(R26.Method == methodNames(m), :);
    if isempty(Bm), continue; end
    keyB = Bm.File + "#" + string(Bm.Seed);
    [okP, locB] = ismember(keyP, keyB);
    for v = 1:numel(sigVars)
        a = double(Pp.(sigVars{v})(okP));
        b = double(Bm.(sigVars{v})(locB(okP)));
        k = isfinite(a) & isfinite(b);
        if nnz(k) < 2, continue; end
        d = a(k) - b(k);
        [lo, hi] = bootMeanCI(d, nBoot);
        sRows(end+1,:) = {methodNames(m), string(sigVars{v}), nnz(k), ...
            mean(a(k)), mean(b(k)), mean(d), lo, hi, signRankP(d)}; %#ok<SAGROW>
    end
end

A27s = D27(D27.Region == "Attack", :);
N27s = D27(D27.Region == "Normal", :);
decPairs = {"Secured_vs_NoDefense (attack rows)", "DII", A27s.DII_Secured, A27s.DII_NoDefense; ...
            "Secured_vs_NoDefense (attack rows)", "Pcmd_RMSE", A27s.Pcmd_RMSE_Secured, A27s.Pcmd_RMSE_NoDefense; ...
            "Secured_vs_NoDefense (normal rows)", "DII", N27s.DII_Secured, N27s.DII_NoDefense};
for q = 1:size(decPairs, 1)
    a = double(decPairs{q,3}); b = double(decPairs{q,4});
    k = isfinite(a) & isfinite(b);
    if nnz(k) < 2, continue; end
    d = a(k) - b(k);
    [lo, hi] = bootMeanCI(d, nBoot);
    sRows(end+1,:) = {string(decPairs{q,1}), string(decPairs{q,2}), nnz(k), ...
        mean(a(k)), mean(b(k)), mean(d), lo, hi, signRankP(d)}; %#ok<SAGROW>
end

if isempty(sRows)
    warning('STEP 28B: not enough paired scenarios for significance tests.');
else
    Sig = cell2table(sRows, 'VariableNames', {'Comparison','Metric','Pairs', ...
        'Proposed_or_Secured_mean','Other_mean','MeanDiff','CI95_low','CI95_high','Wilcoxon_p'});
    Sig.Comparison = string(Sig.Comparison);
    Sig.Metric = string(Sig.Metric);
    disp(Sig);
    writetable(Sig, fullfile(cfg.outFolder, 'Step28B_Significance.csv'));
end
disp(['Note: p-values are per comparison (no multiple-testing correction); ' ...
      'with few files x seeds report them together with the CIs.']);
disp('STEP 28B COMPLETED.');


%% =====================================================================
%  STEP 29: SENSITIVITY ANALYSIS OF DETECTOR SETTINGS
%  Metrics here are POOLED over scenarios (compare with the pooled
%  Step-28 table, not with the mean-of-scenarios table).
%% =====================================================================
fprintf('\n===== STEP 29: SENSITIVITY ANALYSIS =====\n');

minFlagGrid  = cfg.opMinFlagGrid;
persistGrid  = cfg.opPersistGrid;
scaleGrid    = cfg.opThrScaleGrid;
nSeedsSens   = min(2, cfg.nSeeds);

nG = numel(minFlagGrid) * numel(persistGrid) * numel(scaleGrid);
accTP = zeros(nG,1); accTN = zeros(nG,1); accFP = zeros(nG,1); accFN = zeros(nG,1);
accDet = zeros(nG,1); accEv = zeros(nG,1); accDelay = zeros(nG,1);
accFArun = zeros(nG,1); accNormHours = 0;
[gMinFlag, gPersist, gScale] = ndgrid(minFlagGrid, persistGrid, scaleGrid);
gMinFlag = gMinFlag(:); gPersist = gPersist(:); gScale = gScale(:);

for t = 1:numel(testFiles)

    T = readPMU(fullfile(cfg.cleanFolder, testFiles(t).name));

    for s = 1:nSeedsSens

        seed = 1000*t + s;                       % same seeds as Step 26
        calF = fileCalibration(T, cal, cfg);
        [Ta, GT] = makeAttacks(T, calF, cfg, seed);
        if isempty(GT.events), continue; end

        fprintf('  %s | seed %d\n', testFiles(t).name, seed);

        y = GT.sample.AttackLabel == 1;
        ev = (1:height(Ta))' > cfg.calibRows;
        det = runDetector(Ta, calF, cfg);
        yDil = dilateAfter(y, cfg.eventTolAfter);
        accNormHours = accNormHours + sum(~y & ev) * cal.Ts / 3600;
        smS = scoreMask(y, ev, cfgGet(cfg, 'sampleTolAfter', 0));    % [v13] (34)

        for g = 1:nG
            pred = fuseFlags(det, gMinFlag(g), gPersist(g), cfg.persistM, gScale(g));
            pred(~ev) = false;

            mt = binMetrics(y(smS), pred(smS));                     % [v13]
            accTP(g) = accTP(g) + mt.TP;  accTN(g) = accTN(g) + mt.TN;
            accFP(g) = accFP(g) + mt.FP;  accFN(g) = accFN(g) + mt.FN;

            [dtc, dly] = eventDetection(GT.events, pred, cfg.eventTolAfter);
            accDet(g) = accDet(g) + sum(dtc);
            accEv(g) = accEv(g) + numel(dtc);
            accDelay(g) = accDelay(g) + sum(dly(dtc));
            accFArun(g) = accFArun(g) + countRuns(pred & ~yDil & ev, cfg.faMergeRows);
        end
    end
end

Recall = accTP ./ max(accTP + accFN, 1);
Precision = accTP ./ max(accTP + accFP, 1);
F1 = 2*Precision.*Recall ./ max(Precision + Recall, eps);
FPR = accFP ./ max(accFP + accTN, 1);
EventDetectionRate = accDet ./ max(accEv, 1);
MeanDelaySec = (accDelay ./ max(accDet, 1)) * cal.Ts;
MeanDelaySec(accDet == 0) = NaN;
FalseAlarmsPerHour = accFArun / max(accNormHours, eps);
IsDefault = gMinFlag == cfg.minFlaggedStat & gPersist == cfg.persistK & gScale == cfg.thrScale;

S29 = table(gScale, gMinFlag, gPersist, IsDefault, Precision, Recall, F1, FPR, ...
    EventDetectionRate, MeanDelaySec, FalseAlarmsPerHour, ...
    'VariableNames', {'ThresholdScale','MinFlaggedSignals','PersistK','IsDefault', ...
    'Precision','Recall','F1','FPR','EventDetectionRate', ...
    'MeanDelaySec','FalseAlarmsPerHour'});

disp(S29);
writetable(S29, fullfile(cfg.outFolder, 'Step29_Sensitivity.csv'));

fig29 = figure('Color', 'w', 'Position', [100 100 760 520]);
scatter(FalseAlarmsPerHour, EventDetectionRate, 50, F1, 'filled'); hold on;
plot(FalseAlarmsPerHour(IsDefault), EventDetectionRate(IsDefault), 'ko', ...
    'MarkerSize', 12, 'LineWidth', 1.5);
gSel = find(IsDefault, 1);
if ~isempty(gSel)
    text(FalseAlarmsPerHour(gSel), EventDetectionRate(gSel), ...
        sprintf('  selected: \\lambda=%g, m=%d, K=%d', gScale(gSel), ...
        gMinFlag(gSel), gPersist(gSel)), 'FontSize', 9);
end
hold off; grid on; colorbar;
xlabel('False alarms per hour (normal rows)');
ylabel('Event detection rate');
title({'STEP 29: detector setting trade-off', ...
       '(colour = pooled F1, circle = selected in Step 24B)'});
safeSave(fig29, fullfile(cfg.outFolder, 'Step29_Sensitivity.png'));   % [FIX]
close(fig29);

disp('STEP 29 COMPLETED.');

%% =====================================================================
%  STEP 30: OBJECTIVE-COMPLIANCE SUMMARY
%% =====================================================================
fprintf('\n===== STEP 30: OBJECTIVE-COMPLIANCE SUMMARY =====\n');

out = cfg.outFolder;
P28 = readtable(fullfile(out, 'Step28_PaperTable.csv'));
Q28 = readtable(fullfile(out, 'Step28_DetectionByMethod_Pooled.csv'));   % [v5]
D28 = readtable(fullfile(out, 'Step28_DecisionIntegritySummary.csv'));
R25s = readtable(fullfile(out, 'Step25_CleanFalseAlarms.csv'));
S29s = readtable(fullfile(out, 'Step29_Sensitivity.csv'));
TGT = readtable(fullfile(out, 'Step28_DetectionByTarget.csv'));
TGT.Target = string(TGT.Target);
vOnly = NaN; iOnly = NaN; fOnly = NaN;
if any(TGT.Target == "Voltage"),   vOnly = TGT.Detected_mean(find(TGT.Target == "Voltage", 1));   end
if any(TGT.Target == "Current"),   iOnly = TGT.Detected_mean(find(TGT.Target == "Current", 1));   end
if any(TGT.Target == "Frequency"), fOnly = TGT.Detected_mean(find(TGT.Target == "Frequency", 1)); end

P28.Method = string(P28.Method);
Q28.Method = string(Q28.Method);
D28.Region = string(D28.Region);
R25s.Method = string(R25s.Method);

pR = P28.Method == "Proposed_Full";
bR = P28.Method == "Baseline_GlobalZ_Step16";
sR = P28.Method == "Ablation_StatOnly";
hR = P28.Method == "Ablation_PhysicsOnly";
qR = Q28.Method == "Proposed_Full";
aR = D28.Region == "Attack";
nR = D28.Region == "Normal";

Component = [
    "Secure: attack detection on held-out files (no oracle)"
    "Secure: attack detection on held-out files (no oracle)"
    "Secure: attack detection on held-out files (no oracle)"
    "Secure: attack detection on held-out files (no oracle)"
    "Improvement over existing rule (Step-16 global z)"
    "Improvement over related-paper detectors (same data)"
    "Network-level: value of multi-PMU physics checks"
    "Network-level: value of multi-PMU physics checks"
    "Decision integrity under attack"
    "Decision integrity under attack"
    "Decision integrity under attack"
    "Decision integrity under attack"
    "No harm to decisions in normal operation"
    "False alarms on clean held-out data"
    "Robustness to detector settings"
    "Secure: single-group attacks"
    "Secure: single-group attacks"
    "Secure: single-group attacks"
    ];

Evidence = [
    "Event detection rate, alarm onset (Proposed)"
    "Sample-level F1, mean over scenarios (Proposed)"
    "Sample-level F1, pooled (Proposed)"
    "Mean detection delay, s (Proposed)"
    "F1 gain: Proposed - Baseline"
    "F1 gain: Proposed - best related-paper detector (chi-square / integral)"
    "Event detection rate: Statistical-only ablation"
    "Event detection rate: Physics-only ablation"
    "BESS dispatch agreement, attack rows: no defense"
    "BESS dispatch agreement, attack rows: secured"
    "Decision Integrity Index, attack rows: no defense"
    "Decision Integrity Index, attack rows: secured"
    "Decision Integrity Index, normal rows: secured"
    "False alarm events per hour (Proposed, clean test files)"
    "Settings with event detection rate >= 0.9 (of grid)"
    "Detection rate: frequency-only attacks"
    "Detection rate: voltage-only attacks"
    "Detection rate: current-only attacks"
    ];

Value = [
    P28.EventDetectionRate_mean(pR)
    P28.F1_mean(pR)
    Q28.F1_pooled(qR)
    P28.MeanDelaySec_mean(pR)
    P28.F1_mean(pR) - P28.F1_mean(bR)
    P28.F1_mean(pR) - max([P28.F1_mean(P28.Method == "Baseline_ChiSquare"); ...
                           P28.F1_mean(P28.Method == "Baseline_Integral"); -Inf])
    P28.EventDetectionRate_mean(sR)
    P28.EventDetectionRate_mean(hR)
    D28.FreqDecisionAgree_NoDefense_mean(aR)
    D28.FreqDecisionAgree_Secured_mean(aR)
    D28.DII_NoDefense_mean(aR)
    D28.DII_Secured_mean(aR)
    D28.DII_Secured_mean(nR)
    mean(R25s.FalseAlarmsPerHour(R25s.Method == "Proposed_Full"), 'omitnan')
    mean(S29s.EventDetectionRate >= 0.9)
    fOnly
    vOnly
    iOnly
    ];

Source = ["Step 28"; "Step 28"; "Step 28"; "Step 28"; "Step 28"; "Step 28"; "Step 28"; ...
          "Step 28"; "Step 27/28"; "Step 27/28"; "Step 27/28"; "Step 27/28"; ...
          "Step 27/28"; "Step 25"; "Step 29"; "Step 28"; "Step 28"; "Step 28"];

Compliance = table(Component, Evidence, Value, Source);
disp(Compliance);
writetable(Compliance, fullfile(out, 'Step30_ObjectiveCompliance.csv'));

disp(['Interpretation: the objective is supported when detection holds on ' ...
      'held-out files, the proposed method beats the Step-16 rule, the ' ...
      'secured BESS dispatch agreement is clearly above the no-defense ' ...
      'value under attack, and normal-operation decisions stay near 1.']);
disp('Limits: synthetic attacks, assumed decision rules, one microgrid ');
disp('dataset. Communication-level metrics: see Step 31.');
disp('STEP 30 COMPLETED.');


%% =====================================================================
%  STEP 31: COMMUNICATION-LEVEL METRICS (packet loss, latency, jitter)
%% =====================================================================
fprintf('\n===== STEP 31: COMMUNICATION-LEVEL METRICS =====\n');

cfg.commRawPattern = 'sigId-*-PMU.csv';
cfg.commSeeds      = 1;
cfg.commBurstLen   = 10;

% {name, long-run loss probability, burst loss?, latency (s)}
commScen = {
    'Ideal',             0.00, false, 0.000
    'RandomLoss_1pct',   0.01, false, 0.000
    'RandomLoss_5pct',   0.05, false, 0.000
    'RandomLoss_10pct',  0.10, false, 0.000
    'BurstLoss_5pct',    0.05, true,  0.000
    'Latency_20ms',      0.00, false, 0.020
    'Latency_50ms',      0.00, false, 0.050
    'Latency_100ms',     0.00, false, 0.100
    'Loss5pct_Lat50ms',  0.05, false, 0.050
    };
nCS = size(commScen, 1);

%% 31A TIMESTAMP QUALITY OF THE ARCHIVED PMU FILES
% Note: these are archived files with uniform timestamps; they describe
% the archive, not the live communication network.
rawFiles = dir(fullfile(cfg.dataFolder, cfg.commRawPattern));
rawFolder = cfg.dataFolder;
if isempty(rawFiles)
    warning('Raw files not found in %s; cleaned files used for 31A.', cfg.dataFolder);
    rawFiles = dir(fullfile(cfg.cleanFolder, 'sigId-*-PMU_cleaned.csv'));
    rawFolder = cfg.cleanFolder;
end

r31a = {}; dev31 = {};
for k = 1:numel(rawFiles)
    Tq = readPMU(fullfile(rawFolder, rawFiles(k).name));
    iT = find(strcmpi(Tq.Properties.VariableNames, 'Time'), 1);
    if isempty(iT), continue; end
    tq = Tq{:, iT};
    if isdatetime(tq) || isduration(tq)
        tq = seconds(tq - tq(1));
    else
        tq = double(tq) * cfg.timeToSeconds;
    end
    tq = tq(:);
    dq = diff(tq);
    dPos = dq(dq > 0 & isfinite(dq));
    if isempty(dPos), continue; end

    TsN    = median(dPos);
    nRecv  = numel(unique(tq(isfinite(tq))));
    nExp   = round((max(tq) - min(tq)) / TsN) + 1;
    nMiss  = max(0, nExp - nRecv);
    isGap  = dq > 1.5 * TsN;
    okInt  = dq > 0 & dq <= 1.5 * TsN;
    jitMs  = 1000 * std(dq(okInt), 'omitnan');
    kq     = round((tq - tq(1)) / TsN);
    devMs  = 1000 * max(abs((tq - tq(1)) - kq * TsN), [], 'omitnan');
    maxGap = 1000 * max([0; dq(isGap)]);

    r31a(end+1,:) = {string(rawFiles(k).name), 1/TsN, nExp, nRecv, ...
        100*nMiss/max(nExp,1), sum(isGap), maxGap, jitMs, devMs, ...
        sum(dq == 0), sum(dq < 0)}; %#ok<AGROW>

    vnq = Tq.Properties.VariableNames;
    vnq = vnq(contains(vnq, '.'));
    preq = unique(extractBefore(string(vnq), '.'));
    for q = 1:numel(preq)
        cq = vnq(startsWith(vnq, preq(q) + "."));
        try
            A = Tq{:, cq};
            if isnumeric(A)
                dev31(end+1,:) = {string(rawFiles(k).name), preq(q), ...
                    100 * mean(all(~isfinite(A), 2))}; %#ok<AGROW>
            end
        catch
        end
    end
end

if ~isempty(r31a)
    R31A = cell2table(r31a, 'VariableNames', {'File','ReportingRateFps', ...
        'FramesExpected','FramesReceived','FrameLossPercent','Gaps', ...
        'MaxGapMs','IntervalJitterMs','MaxTimestampDeviationMs', ...
        'DuplicateFrames','OutOfOrderFrames'});
    writetable(R31A, fullfile(cfg.outFolder, 'Step31A_MeasuredLinkQuality.csv'));

    v31 = {'ReportingRateFps','FrameLossPercent','Gaps','MaxGapMs', ...
           'IntervalJitterMs','MaxTimestampDeviationMs','DuplicateFrames','OutOfOrderFrames'};
    Metric = string(v31(:));
    Mean = nan(numel(v31),1); Max = nan(numel(v31),1);
    for v = 1:numel(v31)
        x = double(R31A.(v31{v}));
        Mean(v) = mean(x, 'omitnan'); Max(v) = max(x, [], 'omitnan');
    end
    S31A = table(Metric, Mean, Max);
    disp('--- 31A: timestamp quality of the archived PMU files (all files) ---');
    disp(S31A);
    disp('Note: uniform archived timestamps; this is not a live-network measurement.');
    writetable(S31A, fullfile(cfg.outFolder, 'Step31A_MeasuredLinkQuality_Summary.csv'));
end

if ~isempty(dev31)
    DEV31 = cell2table(dev31, 'VariableNames', {'File','PMU','StreamDropoutPercent'});
    S31dev = summarizeBy(DEV31, 'PMU', {'StreamDropoutPercent'});
    disp('--- 31A: per-PMU stream dropout (% of rows with no data from that PMU) ---');
    disp(S31dev);
    writetable(S31dev, fullfile(cfg.outFolder, 'Step31A_PMUStreamDropout.csv'));
end

%% 31B DETECTION AND DECISION INTEGRITY UNDER NETWORK IMPAIRMENTS
r31 = {};
cpuSec = 0; cpuFrames = 0;

for t = 1:numel(testFiles)

    fileName = testFiles(t).name;
    T = readPMU(fullfile(cfg.cleanFolder, fileName));

    Xc     = loadSignals(T, cal.sig);
    fClean = Xc(:, cal.idxF);
    Vclean = rowMean(Xc(:, cal.idxV));
    Iclean = rowMax(Xc(:, cal.idxI));
    [Pc, Sc] = freqDecision(fClean, cal, cfg);
    Ac = voltDecision(Vclean, cal, cfg);
    Kc = tripDecision(Iclean, cal);

    calF = fileCalibration(T, cal, cfg);

    for s = 1:cfg.commSeeds

        seed = 1000*t + s;
        [Ta, GT] = makeAttacks(T, calF, cfg, seed);
        if isempty(GT.events), continue; end
        fprintf('  %s | seed %d | %d link scenarios\n', fileName, seed, nCS);

        y = GT.sample.AttackLabel == 1;
        ev = (1:height(Ta))' > cfg.calibRows;
        yDil = dilateAfter(y, cfg.eventTolAfter);
        normHours = sum(~y & ev) * cal.Ts / 3600;
        reg = {y & ev, ~y & ev};

        for c = 1:nCS
            dRows = round(commScen{c,4} / cal.Ts);
            [Tr, lostFrac] = commImpair(Ta, commScen{c,2}, commScen{c,3}, ...
                cfg.commBurstLen, dRows, 77000 + 100*seed + c);

            tc = tic;
            det = runDetector(Tr, calF, cfg);
            el = toc(tc);
            if c == 1
                cpuSec = cpuSec + el;
                cpuFrames = cpuFrames + height(Tr);
            end

            pr = det.concern; pr(~ev) = false;
            sm31 = scoreMask(y, ev, cfgGet(cfg, 'sampleTolAfter', 0)); % [v13] (34)
            mt = binMetrics(y(sm31), pr(sm31));
            [dtc, dly] = eventDetection(GT.events, pr, cfg.eventTolAfter);
            far = countRuns(pr & ~yDil & ev, cfg.faMergeRows) / max(normHours, eps);

            [fSec, Vsec, Isec] = mitigate(det, calF);
            [~, Sa] = freqDecision(det.fB, cal, cfg);
            [~, Ss] = freqDecision(fSec,   cal, cfg);
            Aa = voltDecision(rowMean(det.X(:, cal.idxV)), cal, cfg);
            As = voltDecision(Vsec, cal, cfg);
            Ka = tripDecision(rowMax(det.X(:, cal.idxI)), cal);
            Ks = tripDecision(Isec, cal);

            dii = nan(2,2);
            for r = 1:2
                mF = reg{r} & isfinite(Pc);
                mV = reg{r} & isfinite(Vclean);
                mI = reg{r} & isfinite(Iclean);
                dii(r,1) = mean([agree(Sa,Sc,mF) agree(Aa,Ac,mV) agree(Ka,Kc,mI)], 'omitnan');
                dii(r,2) = mean([agree(Ss,Sc,mF) agree(As,Ac,mV) agree(Ks,Kc,mI)], 'omitnan');
            end

            r31(end+1,:) = {string(fileName), seed, string(commScen{c,1}), ...
                100*commScen{c,2}, 1000*commScen{c,4}, 100*lostFrac, ...
                mt.F1, mean(dtc), mean(dly(dtc)) * cal.Ts, far, ...
                dii(1,1), dii(1,2), dii(2,1), dii(2,2)}; %#ok<AGROW>
        end
    end
end

if isempty(r31)
    warning('STEP 31B: no scenarios were generated.');
else
    R31 = cell2table(r31, 'VariableNames', {'File','Seed','Scenario', ...
        'ConfiguredLossPercent','LatencyMs','AchievedLossPercent','F1', ...
        'EventDetectionRate','MeanDetectionDelaySec','FalseAlarmsPerHour', ...
        'DII_Attack_NoDefense','DII_Attack_Secured', ...
        'DII_Normal_NoDefense','DII_Normal_Secured'});
    R31.File = string(R31.File);
    R31.Scenario = string(R31.Scenario);
    writetable(R31, fullfile(cfg.outFolder, 'Step31B_LinkImpairments_PerScenario.csv'));

    S31 = summarizeBy(R31, 'Scenario', {'AchievedLossPercent','LatencyMs','F1', ...
        'EventDetectionRate','MeanDetectionDelaySec','FalseAlarmsPerHour', ...
        'DII_Attack_NoDefense','DII_Attack_Secured', ...
        'DII_Normal_NoDefense','DII_Normal_Secured'});

    cpuMsPerFrame = 1000 * cpuSec / max(cpuFrames, 1);
    S31.ProcessingMsPerFrame = repmat(cpuMsPerFrame, height(S31), 1);
    S31.EndToEndDecisionLatencyMs = 1000 * S31.MeanDetectionDelaySec_mean + cpuMsPerFrame;

    P31 = S31(:, {'Scenario','AchievedLossPercent_mean','LatencyMs_mean','F1_mean', ...
        'EventDetectionRate_mean','FalseAlarmsPerHour_mean', ...
        'DII_Attack_NoDefense_mean','DII_Attack_Secured_mean', ...
        'DII_Normal_Secured_mean','EndToEndDecisionLatencyMs'});
    disp('--- 31B: detection and decision integrity under link impairments ---');
    disp(P31);
    writetable(S31, fullfile(cfg.outFolder, 'Step31B_LinkImpairments_Summary.csv'));
    writetable(P31, fullfile(cfg.outFolder, 'Step31B_PaperTable.csv'));

    fig31 = figure('Color', 'w', 'Position', [100 100 1100 560]);
    xs = categorical(S31.Scenario, S31.Scenario);
    subplot(1,2,1);
    bar(xs, [S31.F1_mean, S31.EventDetectionRate_mean]); grid on;
    set(gca, 'TickLabelInterpreter', 'none');                        % [v8]
    legend('F1','Event detection rate','Location','southoutside');
    title('Detection under link impairments');
    subplot(1,2,2);
    bar(xs, [S31.DII_Attack_NoDefense_mean, S31.DII_Attack_Secured_mean, ...
             S31.DII_Normal_Secured_mean]); grid on;
    set(gca, 'TickLabelInterpreter', 'none');                        % [v8]
    ylim([min(0.8, min(S31.DII_Attack_NoDefense_mean) - 0.02) 1.005]);
    legend('DII attack: no defense','DII attack: secured','DII normal: secured', ...
           'Location','southoutside');
    title('Decision integrity under link impairments');
    safeSave(fig31, fullfile(cfg.outFolder, 'Step31B_LinkImpairments.png'));   % [FIX]
    close(fig31);

    iId = find(S31.Scenario == "Ideal", 1);
    fprintf('\n=============== STEP 31 KEY RESULTS ===============\n');
    if cpuMsPerFrame < 1000*cal.Ts, rtTxt = 'real-time feasible'; else, rtTxt = 'NOT real-time'; end
    fprintf('Detector processing time: %.4f ms per frame (frame interval %.2f ms) -> %s\n', ...
        cpuMsPerFrame, 1000*cal.Ts, rtTxt);
    for c = 1:height(S31)
        fprintf('%-18s | loss %5.2f %% | latency %5.0f ms | F1 %.3f | detect %.3f | FA/h %6.1f | DII att sec %.4f | DII norm sec %.4f | E2E %.0f ms\n', ...
            S31.Scenario(c), S31.AchievedLossPercent_mean(c), S31.LatencyMs_mean(c), ...
            S31.F1_mean(c), S31.EventDetectionRate_mean(c), S31.FalseAlarmsPerHour_mean(c), ...
            S31.DII_Attack_Secured_mean(c), S31.DII_Normal_Secured_mean(c), ...
            S31.EndToEndDecisionLatencyMs(c));
    end
    if ~isempty(iId)
        fprintf('F1 drop, worst link scenario vs ideal: %.3f\n', ...
            S31.F1_mean(iId) - min(S31.F1_mean));
    end
end
disp(['Note: link impairments are emulated; real network latency was not measured. ' ...
      'Latency results compare delayed decisions with on-time clean decisions.']);
disp('STEP 31 COMPLETED.');


%% =====================================================================
%  STEP 32: PAPER FIGURES
%% =====================================================================
fprintf('\n===== STEP 32: PAPER FIGURES =====\n');

out    = cfg.outFolder;
figDir = fullfile(out, 'Paper_Figures');
if ~exist(figDir, 'dir'), mkdir(figDir); end

cProp = [0.000 0.447 0.741];
cBase = [0.850 0.325 0.098];
cAbl  = [0.600 0.600 0.600];
cNorm = [0.466 0.674 0.188];

%% Fig 1: detection performance by method
SM = readtable(fullfile(out, 'Step28_DetectionByMethod.csv'));
SM.Method = string(SM.Method);
mOrder = ["Proposed_Full","Ablation_PhysicsOnly","Ablation_StatOnly","Baseline_GlobalZ_Step16", ...
          "Baseline_ChiSquare","Baseline_Integral"];                   % [v10]
mLabel = ["Proposed","Physics-only","Statistical-only","Baseline (global z)", ...
          "Chi-square [Wu 2023]","Integral [Sun 2025]"];
[okM, locM] = ismember(mOrder, SM.Method);
locM = locM(okM); mLabel = mLabel(okM);
mCol = [cProp; cAbl; cAbl; cBase; cBase; cBase]; mCol = mCol(okM, :);   % [v10]

mets   = {'F1','MCC','EventDetectionRate','FalseAlarmsPerHour'};
mTitle = {'(a) F1-score','(b) MCC','(c) Event detection rate','(d) False alarm events per hour (log scale)'};
fig1 = figure('Color','w','Position',[80 80 1100 720]);
for p = 1:4
    subplot(2,2,p);
    mu = SM.([mets{p} '_mean'])(locM);
    sd = SM.([mets{p} '_std'])(locM);
    xb = 1:numel(mu);
    b = bar(xb, mu, 0.6, 'FaceColor', 'flat');
    b.CData = mCol;
    hold on;
    errorbar(xb, mu, zeros(size(sd)), sd, 'k.', 'LineWidth', 1);
    for i = 1:numel(mu)
        text(xb(i), mu(i), sprintf('%.3g', mu(i)), 'HorizontalAlignment','center', ...
            'VerticalAlignment','bottom', 'FontSize', 9);
    end
    hold off; grid on;
    xticks(xb); xticklabels(mLabel); xtickangle(15);
    title(mTitle{p});
    if p == 4
        set(gca, 'YScale', 'log'); b.BaseValue = 1;
    else
        ylim([0 1.05]);
    end
end
sgtitle('Detection on held-out files (mean \pm std over files and seeds)');
saveFig(fig1, fullfile(figDir, 'Fig1_DetectionByMethod'));

%% Fig 2: detection by attack type, magnitude and target group
E = readtable(fullfile(out, 'Step26_EventLevel.csv'));
E.Method = string(E.Method); E.Type = string(E.Type); E.Target = string(E.Target);
E.Detected = toLogicalCol(E.Detected);
if iscell(E.Magnitude), E.Magnitude = str2double(E.Magnitude); end
if iscell(E.DelaySec),  E.DelaySec  = str2double(E.DelaySec);  end
cmpM = ["Proposed_Full","Baseline_GlobalZ_Step16"];

types = ["FDIA_Bias","Stealthy_FDIA","Gradual_Bias","Burst","Replay","Coordinated_FDIA"];   % [v12]
types = types(ismember(types, unique(E.Type)));
targets = ["Frequency","Voltage","Current","All","Coordinated"];   % [v12]
targets = targets(ismember(targets, unique(E.Target)));
mags = unique(double(E.Magnitude(E.Type ~= "Replay")));
mags = mags(isfinite(mags))';

DT = nan(numel(types), 2); DG = nan(numel(targets), 2); DM = nan(numel(mags), 2);
for m = 1:2
    sel = E.Method == cmpM(m);
    for i = 1:numel(types),   DT(i,m) = mean(E.Detected(sel & E.Type == types(i))); end
    for i = 1:numel(targets), DG(i,m) = mean(E.Detected(sel & E.Target == targets(i))); end
    for i = 1:numel(mags)
        DM(i,m) = mean(E.Detected(sel & E.Type ~= "Replay" & double(E.Magnitude) == mags(i)));
    end
end

fig2 = figure('Color','w','Position',[80 80 1250 420]);
subplot(1,3,1);
b = bar(DT, 'grouped'); b(1).FaceColor = cProp; b(2).FaceColor = cBase;
xticks(1:numel(types)); xticklabels(strrep(types, '_', ' ')); xtickangle(20);
ylim([0 1.05]); grid on; ylabel('Event detection rate');
title('(a) By attack type'); legend('Proposed','Baseline','Location','best');

subplot(1,3,2);
plot(mags, DM(:,1), '-o', 'Color', cProp, 'LineWidth', 1.5, 'MarkerFaceColor', cProp); hold on;
plot(mags, DM(:,2), '-s', 'Color', cBase, 'LineWidth', 1.5, 'MarkerFaceColor', cBase); hold off;
xticks(mags); ylim([0 1.05]); grid on;
xlabel(sprintf('Attack magnitude (\\times %s scale)', cfg.attackScale)); ylabel('Event detection rate');
title('(b) By attack magnitude (replay excluded)'); legend('Proposed','Baseline','Location','best');

subplot(1,3,3);
b = bar(DG, 'grouped'); b(1).FaceColor = cProp; b(2).FaceColor = cBase;
xticks(1:numel(targets)); xticklabels(targets);
ylim([0 1.05]); grid on; ylabel('Event detection rate');
title('(c) By attacked signal group'); legend('Proposed','Baseline','Location','best');
saveFig(fig2, fullfile(figDir, 'Fig2_DetectionByAttack'));

%% Fig 3: decision integrity
D27 = readtable(fullfile(out, 'Step27_DecisionPerScenario.csv'));
D27.Region = string(D27.Region);
A27 = D27(D27.Region == "Attack", :);
N27 = D27(D27.Region == "Normal", :);
msd = @(x) [mean(x, 'omitnan'), std(x, 'omitnan')];

fig3 = figure('Color','w','Position',[80 80 1250 420]);

subplot(1,3,1);
a1 = msd(A27.DII_NoDefense); a2 = msd(A27.DII_Secured);
n1 = msd(N27.DII_NoDefense); n2 = msd(N27.DII_Secured);
Y = [a1(1) a2(1); n1(1) n2(1)]; SD = [a1(2) a2(2); n1(2) n2(2)];
b = bar(Y, 'grouped'); b(1).FaceColor = cBase; b(2).FaceColor = cProp;
addGroupErr(b, Y, SD);
xticks(1:2); xticklabels({'Under attack','Normal operation'});
ylim([min(0.8, min(Y(:)) - 0.05) 1.02]); grid on; ylabel('Decision Integrity Index');
title('(a) DII'); legend('No defense','Secured','Location','southwest');

subplot(1,3,2);
Yd = [mean(A27.FreqDecisionAgree_NoDefense,'omitnan') mean(A27.FreqDecisionAgree_Secured,'omitnan');
      mean(A27.VoltAlarmAgree_NoDefense,'omitnan')   mean(A27.VoltAlarmAgree_Secured,'omitnan');
      mean(A27.TripAgree_NoDefense,'omitnan')        mean(A27.TripAgree_Secured,'omitnan')];
SDd = [std(A27.FreqDecisionAgree_NoDefense,'omitnan') std(A27.FreqDecisionAgree_Secured,'omitnan');
       std(A27.VoltAlarmAgree_NoDefense,'omitnan')   std(A27.VoltAlarmAgree_Secured,'omitnan');
       std(A27.TripAgree_NoDefense,'omitnan')        std(A27.TripAgree_Secured,'omitnan')];
b = bar(Yd, 'grouped'); b(1).FaceColor = cBase; b(2).FaceColor = cProp;
addGroupErr(b, Yd, SDd);
xticks(1:3); xticklabels({'BESS dispatch','Voltage alarm','Over-current trip'});
ylim([min(0.6, min(Yd(:)) - 0.05) 1.02]); grid on; ylabel('Agreement with clean decision');
title('(b) Per-decision agreement (attack rows)'); legend('No defense','Secured','Location','southwest');

subplot(1,3,3);
w1 = msd(A27.WrongFreqActions_NoDefense); w2 = msd(A27.WrongFreqActions_Secured);
r1 = msd(A27.Pcmd_RMSE_NoDefense);        r2 = msd(A27.Pcmd_RMSE_Secured);
yyaxis left;
bar([1 2], [w1(1) w2(1)], 0.5, 'FaceColor', cProp); hold on;
errorbar([1 2], [w1(1) w2(1)], [0 0], [w1(2) w2(2)], 'k.', 'LineWidth', 1);
ylabel('Wrong BESS actions per scenario');
yyaxis right;
plot([1 2], [r1(1) r2(1)], '-o', 'Color', cBase, 'LineWidth', 1.5, 'MarkerFaceColor', cBase);
ylabel('BESS P_{cmd} RMSE (pu)');
hold off; xlim([0.4 2.6]); xticks([1 2]); xticklabels({'No defense','Secured'}); grid on;
title('(c) Wrong actions and dispatch error');
saveFig(fig3, fullfile(figDir, 'Fig3_DecisionIntegrity'));

%% Fig 4: detection-delay CDF per attack type (proposed, detected events)
EP = E(E.Method == "Proposed_Full" & E.Detected, :);
fig4 = figure('Color','w','Position',[80 80 700 480]);
hold on;
cmap = lines(numel(types));
leg = strings(0);
for i = 1:numel(types)
    d = sort(double(EP.DelaySec(EP.Type == types(i))));
    d = d(isfinite(d));
    if isempty(d), continue; end
    stairs([0; d], [0; (1:numel(d))' / numel(d)], 'LineWidth', 1.6, 'Color', cmap(i,:));
    leg(end+1) = sprintf('%s (median %.2f s)', strrep(types(i), '_', ' '), median(d)); %#ok<SAGROW>
end
hold off; grid on; ylim([0 1.02]);
xlabel('Detection delay (s)'); ylabel('Empirical CDF');
title('Detection delay of the proposed method (alarm onset)');
legend(cellstr(leg), 'Location', 'southeast');
saveFig(fig4, fullfile(figDir, 'Fig4_DelayCDF'));

%% Fig 5: physics residuals on one attack scenario
t1 = 1;
T = readPMU(fullfile(cfg.cleanFolder, testFiles(t1).name));
calF = fileCalibration(T, cal, cfg);
[Ta, GT] = makeAttacks(T, calF, cfg, 1000*t1 + 1);
if ~isempty(GT.events)
    det = runDetector(Ta, calF, cfg);
    lam = cfg.thrScale;
    tt  = ((1:height(Ta))' - 1) * cal.Ts;
    y   = GT.sample.AttackLabel == 1;
    Xc  = loadSignals(T, cal.sig);
    clip = @(r) min(r, 10);

    zN = max(abs(det.Z) ./ (det.zThr * lam), [], 2);
    fN = abs(det.crossRes) ./ (det.crossThr * lam);
    vN = abs(det.vRes)     ./ (det.crossVThr * lam);
    iN = det.iCM ./ (det.iCMThr * lam);                                % [v8]

    fig5 = figure('Color','w','Position',[80 40 1100 1000]);
    ax = gobjects(6,1);
    ax(1) = subplot(6,1,1);
    plot(tt, Xc(:, cal.idxF), 'k'); hold on; plot(tt, det.fB, 'Color', cBase); hold off;
    ylabel('BESS f (Hz)'); legend('Clean','Received (attacked)','Location','best','AutoUpdate','off');
    title(sprintf('%s, seed %d', testFiles(t1).name, 1000*t1 + 1), 'Interpreter', 'none');
    ax(2) = subplot(6,1,2); plot(tt, clip(zN), 'Color', cAbl);
    ylabel({'Statistical','|z|/thr'});
    ax(3) = subplot(6,1,3); plot(tt, clip(fN), 'Color', cProp);
    ylabel({'Cross-PMU f','|r|/thr'});
    ax(4) = subplot(6,1,4); plot(tt, clip(vN), 'Color', cNorm);
    ylabel({'Cross-PMU V','|r|/thr'});
    ax(5) = subplot(6,1,5); plot(tt, clip(iN), 'Color', [0.49 0.18 0.56]);
    ylabel({'Current CM','RMS/thr'});
    for k = 2:5, axes(ax(k)); yline(1, 'r--'); ylim([0 10]); end %#ok<LAXES>
    ax(6) = subplot(6,1,6);
    stairs(tt, double(det.concern), 'Color', cProp, 'LineWidth', 1.2);
    ylim([-0.1 1.3]); ylabel('Alarm'); xlabel('Time (s)');
    for k = 1:6, shadeRuns(ax(k), tt, y); grid(ax(k), 'on'); end
    linkaxes(ax, 'x');
    saveFig(fig5, fullfile(figDir, 'Fig5_PhysicsResiduals'));
end

%% Fig 6: robustness to packet loss and latency
f31 = fullfile(out, 'Step31B_LinkImpairments_Summary.csv');
if isfile(f31)
    S31 = readtable(f31);
    S31.Scenario = string(S31.Scenario);
    lossSc = ["Ideal","RandomLoss_1pct","RandomLoss_5pct","RandomLoss_10pct"];
    latSc  = ["Ideal","Latency_20ms","Latency_50ms","Latency_100ms"];
    [okL, iL] = ismember(lossSc, S31.Scenario);
    [okT, iT] = ismember(latSc,  S31.Scenario);
    if all(okL) && all(okT)
        fig6 = figure('Color','w','Position',[80 80 1100 720]);
        xs = {S31.AchievedLossPercent_mean(iL), S31.LatencyMs_mean(iT)};
        ii = {iL, iT};
        xl = {'Packet loss (%)', 'Latency (ms)'};
        for c = 1:2
            subplot(2,2,c);
            plot(xs{c}, S31.F1_mean(ii{c}), '-o', 'Color', cProp, 'LineWidth', 1.5); hold on;
            plot(xs{c}, S31.EventDetectionRate_mean(ii{c}), '-s', 'Color', cAbl, 'LineWidth', 1.5);
            hold off; grid on; ylim([0 1]); xlabel(xl{c}); ylabel('Score');
            legend('F1','Event detection rate','Location','southwest');
            title(sprintf('(%s) Detection vs %s', char('a'+c-1), lower(xl{c})));

            subplot(2,2,c+2);
            plot(xs{c}, S31.DII_Attack_NoDefense_mean(ii{c}), '-s', 'Color', cBase, 'LineWidth', 1.5); hold on;
            plot(xs{c}, S31.DII_Attack_Secured_mean(ii{c}),   '-o', 'Color', cProp, 'LineWidth', 1.5);
            plot(xs{c}, S31.DII_Normal_Secured_mean(ii{c}),   '-^', 'Color', cNorm, 'LineWidth', 1.5);
            hold off; grid on; xlabel(xl{c}); ylabel('Decision Integrity Index');
            legend('Attack: no defense','Attack: secured','Normal: secured','Location','southwest');
            title(sprintf('(%s) Decision integrity vs %s', char('c'+c-1), lower(xl{c})));
        end
        saveFig(fig6, fullfile(figDir, 'Fig6_CommRobustness'));
    end
end

%% Fig 7: sources of false alarms on clean held-out data
FS = readtable(fullfile(out, 'Step25_FalseAlarmSources.csv'));
FS.Feature = string(FS.Feature);
[~, o] = sort(FS.ShareOfAlarmSamples, 'ascend');
fig7 = figure('Color','w','Position',[80 80 700 420]);
barh(100 * FS.ShareOfAlarmSamples(o), 'FaceColor', cProp);
yticks(1:height(FS)); yticklabels(FS.Feature(o)); grid on;
set(gca, 'TickLabelInterpreter', 'none');
xlabel('Share of alarm samples on clean test files (%) - checks can overlap');  % [v8]
title('Which check raised the false alarms');
saveFig(fig7, fullfile(figDir, 'Fig7_FalseAlarmSources'));

fprintf('Paper figures saved in:\n%s\n', figDir);
disp('Also use: Step27_DecisionExample_*.png and Step29_Sensitivity.png');
close all;                                              % [FIX] free graphics memory
disp('STEP 32 COMPLETED.');


%% =====================================================================
%  STEP 33: THREE-LAYER CPS FEEDBACK LOOP  (Device <-> Edge <-> Cloud)
%  Ground truth is used ONLY for evaluation, never by any layer.
%% =====================================================================
fprintf('\n===== STEP 33: THREE-LAYER CPS FEEDBACK LOOP =====\n');

if ~exist('cal', 'var') || ~exist('cfg', 'var') || ~isfield(cfg, 'outFolder')
    s24 = load(fullfile('D:\MATLAB CODE\PMU Dataset', 'Step4_Cleaned', ...
        'Step24_28_DecisionIntegrity', 'Step24_Calibration.mat'));
    cal = s24.cal;
    cfg = s24.cfg;
end

files33 = dir(fullfile(cfg.cleanFolder, 'sigId-*-PMU_cleaned.csv'));
[~, ord33] = sort({files33.name});
files33 = files33(ord33);
if isempty(cfg.testFileNames)
    isTest33 = false(numel(files33), 1);
    isTest33(2:2:end) = true;
else
    isTest33 = ismember({files33.name}', cfg.testFileNames);
end
test33 = files33(isTest33);

%% ======================= STEP 33 SETTINGS ============================
c3.outFolder        = fullfile(cfg.outFolder, 'Step33_ThreeLayerFeedback');
c3.nSeeds           = 2;
c3.maxFiles         = Inf;
c3.exampleFile      = 1;

c3.plantGainHzPerPu = 0.20;
c3.plantTauSec      = 2.0;

c3.cmdDelaySec      = 2/120;
c3.rampPuPerSec     = 2.0;
c3.rampSafePuPerSec = 0.5;
c3.staleFrames      = 30;
c3.fRangeHz         = 2.0;
c3.vRangePU         = [0.5 1.5];

c3.quarEnterSec     = Inf;      % default OFF; [v7] chosen in 33.0 on calibration files
c3.selectQuarantine = true;     % [v7]
c3.quarOptions      = [Inf 0.5];% [v7] OFF or ON (0.5 s); ties -> OFF
c3.quarReleaseSec   = 1.0;
c3.riskReleaseMult  = 3;

c3.cloudPeriodSec   = 10;
c3.cloudLatencySec  = 0.5;
c3.cloudHistSec     = 60;
c3.cloudGuardSec    = 2;
c3.cloudMinTrusted  = 600;
c3.cloudAlpha       = 0.5;
c3.cloudMaxStep     = 1.25;
c3.factorRange      = [0.8 3];
c3.useAlarmBudget   = true;
c3.faBudgetPerHour  = cfg.maxFAperHour;
c3.marginalRatio    = 2.0;
c3.budgetStep       = 1.2;
c3.budgetDecay      = 1.05;
c3.budgetMax        = 2.0;
c3.riskHighFrac     = 0.10;

c3.maxIter          = 4;
c3.tolHz            = 1e-3;

if ~exist(c3.outFolder, 'dir'), mkdir(c3.outFolder); end
figDir33 = fullfile(cfg.outFolder, 'Paper_Figures');
if ~exist(figDir33, 'dir'), mkdir(figDir33); end

%% 33.0 [v7] QUARANTINE ON/OFF CHOSEN ON CALIBRATION FILES ONLY
if c3.selectQuarantine
    fprintf('Selecting edge quarantine on calibration files ...\n');
    cal33 = files33(~isTest33);
    cal33 = cal33(2:2:end);                    % validation half of the calibration files
    qOpts = c3.quarOptions;
    qSum = zeros(numel(qOpts), 1);  qDii = zeros(numel(qOpts), 1);  qN = 0;
    for k = 1:numel(cal33)
        T = readPMU(fullfile(cfg.cleanFolder, cal33(k).name));
        calF = fileCalibration(T, cal, cfg);
        N = height(T);
        ev = (1:N)' > cfg.calibRows;
        ref = cpsRunMode(T, T, [], calF, cal, cfg, c3, "NoDefense", []);
        [Ta, GT] = makeAttacks(T, calF, cfg, 700000 + k);
        sc = {T, []};
        if ~isempty(GT.events), sc(end+1, :) = {Ta, GT}; end %#ok<AGROW>
        for q0 = 1:size(sc, 1)
            if isempty(sc{q0,2}), y = false(N,1); else, y = sc{q0,2}.sample.AttackLabel == 1; end
            det0 = [];
            for q = 1:numel(qOpts)
                c3q = c3;  c3q.quarEnterSec = qOpts(q);
                [R, det0] = cpsRunMode(T, sc{q0,1}, sc{q0,2}, calF, cal, cfg, c3q, "Feedback", det0);
                M = cpsMetrics(R, ref, y, ev, sc{q0,2}, cal, cfg);
                qSum(q) = qSum(q) + M.BESSEnergyError_puS;
                qDii(q) = qDii(q) + M.DII_Normal;
            end
            qN = qN + 1;
        end
        fprintf('  %s\n', cal33(k).name);
    end
    QuarEnterSec = qOpts(:);
    MeanBESSEnergyError = qSum / max(qN, 1);
    MeanDII_Normal = qDii / max(qN, 1);
    [~, qb] = min(MeanBESSEnergyError);        % first option (OFF) wins ties
    Selected = false(numel(qOpts), 1);  Selected(qb) = true;
    QTable = table(QuarEnterSec, MeanBESSEnergyError, MeanDII_Normal, Selected);
    disp('--- 33.0 Quarantine selection (calibration files, Feedback mode) ---');
    disp(QTable);
    writetable(QTable, fullfile(c3.outFolder, 'Step33_QuarantineSelection.csv'));
    c3.quarEnterSec = qOpts(qb);
    if isinf(c3.quarEnterSec)
        disp('Selected: edge quarantine OFF');
    else
        fprintf('Selected: edge quarantine ON (%.2f s)\n', c3.quarEnterSec);
    end
end

modes33 = ["NoDefense", "Static", "Feedback"];
fprintf(['Plant: %.2f Hz/pu, tau = %.1f s | cloud period %g s (latency %g s) | ' ...
    'command delay %.1f ms\n'], c3.plantGainHzPerPu, c3.plantTauSec, ...
    c3.cloudPeriodSec, c3.cloudLatencySec, 1000*c3.cmdDelaySec);

%% 33.1 CLOSED-LOOP RUNS
r33 = {};  cl33 = {};  cv33 = {};
ex33 = struct();  exSaved33 = false;
nT33 = min(numel(test33), c3.maxFiles);
tic33 = tic;

for t = 1:nT33

    fileName = test33(t).name;
    T = readPMU(fullfile(cfg.cleanFolder, fileName));
    calF = fileCalibration(T, cal, cfg);
    N = height(T);
    ev = (1:N)' > cfg.calibRows;

    ref = cpsRunMode(T, T, [], calF, cal, cfg, c3, "NoDefense", []);

    scen = {"Clean", 0, T, []};
    for s = 1:c3.nSeeds
        seed = 1000*t + s;
        [Ta, GT] = makeAttacks(T, calF, cfg, seed);
        if isempty(GT.events), continue; end
        scen(end+1, :) = {"Attack", seed, Ta, GT}; %#ok<SAGROW>
    end

    for sc = 1:size(scen, 1)
        scName = scen{sc,1};
        seed   = scen{sc,2};
        Tsc    = scen{sc,3};
        GT     = scen{sc,4};
        if isempty(GT)
            y = false(N, 1);
        else
            y = GT.sample.AttackLabel == 1;
        end
        saveEx = ~exSaved33 && t == min(c3.exampleFile, nT33) && scName == "Attack";
        fprintf('  %s | %-6s | seed %5d |', fileName, scName, seed);

        det0 = [];
        for m = 1:numel(modes33)
            if scName == "Clean" && modes33(m) == "NoDefense"
                continue;
            end
            [R, det0] = cpsRunMode(T, Tsc, GT, calF, cal, cfg, c3, modes33(m), det0);
            M = cpsMetrics(R, ref, y, ev, GT, cal, cfg);
            fprintf(' %s(it %d)', modes33(m), R.iterations);

            r33(end+1, :) = {string(fileName), seed, scName, modes33(m), ...
                M.F1, M.Recall, M.Precision, M.EventDetectionRate, M.MeanDelaySec, ...
                M.FalseAlarmsPerHour, M.AlarmRatePercent, M.DII_Attack, M.DII_Normal, ...
                M.WrongFreqActions_Attack, M.Pcmd_RMSE_Attack, M.FreqDevRMSE_mHz, ...
                M.FreqDevMax_mHz, M.FreqRegulationLoss_mHz, M.BESSEnergyError_puS, ...
                M.DeviceQualityFlagPercent, M.QuarantinePercent, M.QuarantineEpisodes, ...
                M.SafeModePercent, M.CloudUpdates, M.ThresholdChangingUpdates, ...
                M.MeanThresholdFactor, R.iterations, R.convergenceHz}; %#ok<SAGROW>

            cv33(end+1, :) = {string(fileName), seed, scName, modes33(m), ...
                R.iterations, R.convergenceHz, R.converged}; %#ok<SAGROW>

            if modes33(m) == "Feedback"
                for q = 1:size(R.cloudLog, 1)
                    cl33(end+1, :) = [{string(fileName), seed, scName}, ...
                        num2cell(R.cloudLog(q, :))]; %#ok<SAGROW>
                end
            end
            if saveEx
                ex33.(char(modes33(m))) = R;
            end
        end
        fprintf('\n');

        if saveEx
            ex33.ref = ref;  ex33.y = y;  ex33.file = fileName;
            ex33.seed = seed;  ex33.Ts = cal.Ts;
            exSaved33 = true;
        end
    end
end
fprintf('Closed-loop runs finished in %.1f min.\n', toc(tic33)/60);

if isempty(r33)
    error('STEP 33: no runs were produced.');
end

%% 33.2 RESULT TABLES
R33 = cell2table(r33, 'VariableNames', {'File','Seed','Scenario','Mode', ...
    'F1','Recall','Precision','EventDetectionRate','MeanDelaySec', ...
    'FalseAlarmsPerHour','AlarmRatePercent','DII_Attack','DII_Normal', ...
    'WrongFreqActions_Attack','Pcmd_RMSE_Attack','FreqDevRMSE_mHz', ...
    'FreqDevMax_mHz','FreqRegulationLoss_mHz','BESSEnergyError_puS', ...
    'DeviceQualityFlagPercent','QuarantinePercent','QuarantineEpisodes', ...
    'SafeModePercent','CloudUpdates','ThresholdChangingUpdates', ...
    'MeanThresholdFactor','Iterations','ConvergenceHz'});
R33.File = string(R33.File);
R33.Scenario = string(R33.Scenario);
R33.Mode = string(R33.Mode);
R33.Key = R33.Scenario + " | " + R33.Mode;
writetable(R33, fullfile(c3.outFolder, 'Step33_PerScenario.csv'));

vars33 = R33.Properties.VariableNames(5:end-1);
S33 = summarizeBy(R33, 'Key', vars33);
writetable(S33, fullfile(c3.outFolder, 'Step33_Summary.csv'));

CV33 = cell2table(cv33, 'VariableNames', {'File','Seed','Scenario','Mode', ...
    'Iterations','MaxChangeHz','Converged'});
writetable(CV33, fullfile(c3.outFolder, 'Step33_Convergence.csv'));

if ~isempty(cl33)
    CL33 = cell2table(cl33, 'VariableNames', {'File','Seed','Scenario', ...
        'TimeSec','AppliedAtSec','RiskHigh','ConcernFraction','TrustedRows', ...
        'NuisanceAlarms','StatFactorMean','CrossFreqFactor','CrossVoltFactor', ...
        'RocofFactor','VufFactor'});
    writetable(CL33, fullfile(c3.outFolder, 'Step33_CloudUpdates.csv'));
end

keyOrder = ["Attack | NoDefense"; "Attack | Static"; "Attack | Feedback"; ...
            "Clean | Static"; "Clean | Feedback"];
keyOrder = keyOrder(ismember(keyOrder, S33.Key));
[~, oo] = ismember(keyOrder, S33.Key);
P33 = S33(oo, {'Key','EventDetectionRate_mean','F1_mean','MeanDelaySec_mean', ...
    'FalseAlarmsPerHour_mean','DII_Attack_mean','DII_Normal_mean', ...
    'WrongFreqActions_Attack_mean','FreqDevRMSE_mHz_mean','FreqDevMax_mHz_mean', ...
    'BESSEnergyError_puS_mean','QuarantinePercent_mean','SafeModePercent_mean', ...
    'MeanThresholdFactor_mean'});
disp('--- STEP 33: closed-loop CPS results (mean over files and seeds) ---');
disp(P33);
writetable(P33, fullfile(c3.outFolder, 'Step33_PaperTable.csv'));

fb33 = R33(R33.Mode == "Feedback", :);
Path = ["Device -> Edge"; "Edge -> Cloud"; "Cloud -> Edge"; "Cloud -> Edge"; ...
        "Cloud -> Edge"; "Edge -> Device"; "Edge -> Device"; "Edge -> Device"; ...
        "Device -> Grid -> Device"];
Signal = ["Rows with a device quality flag (%)"; ...
          "Edge summaries sent per run"; ...
          "Threshold updates delivered per run"; ...
          "Updates that changed a threshold by > 1 % per run"; ...
          "Mean threshold factor applied (1 = commissioning)"; ...
          "Quarantine episodes per run"; ...
          "Time with a quarantined signal group (%)"; ...
          "Time in BESS safe mode (%)"; ...
          "BESS-driven grid frequency deviation vs clean, attack runs (RMSE, mHz)"];
fbA = fb33(fb33.Scenario == "Attack", :);
Value = [mean(fb33.DeviceQualityFlagPercent, 'omitnan'); ...
         mean(fb33.CloudUpdates, 'omitnan'); ...
         mean(fb33.CloudUpdates, 'omitnan'); ...
         mean(fb33.ThresholdChangingUpdates, 'omitnan'); ...
         mean(fb33.MeanThresholdFactor, 'omitnan'); ...
         mean(fb33.QuarantineEpisodes, 'omitnan'); ...
         mean(fb33.QuarantinePercent, 'omitnan'); ...
         mean(fb33.SafeModePercent, 'omitnan'); ...
         mean(fbA.FreqDevRMSE_mHz, 'omitnan')];
LoopEvidence = table(Path, Signal, Value);
disp('--- STEP 33: activity of each feedback path (Feedback mode) ---');
disp(LoopEvidence);
writetable(LoopEvidence, fullfile(c3.outFolder, 'Step33_FeedbackLoopEvidence.csv'));

%% 33.3 KEY RESULTS
g33 = @(key, var) cpsPick(S33, key, var);
fprintf('\n=============== STEP 33 KEY RESULTS ===============\n');
fprintf('Fixed-point iterations: mean %.2f | converged runs %.1f %%\n', ...
    mean(CV33.Iterations), 100*mean(CV33.Converged));
fprintf('False alarms/hour, clean files   : Static %.1f -> Feedback %.1f\n', ...
    g33("Clean | Static", 'FalseAlarmsPerHour_mean'), g33("Clean | Feedback", 'FalseAlarmsPerHour_mean'));
fprintf('False alarms/hour, attacked files: Static %.1f -> Feedback %.1f\n', ...
    g33("Attack | Static", 'FalseAlarmsPerHour_mean'), g33("Attack | Feedback", 'FalseAlarmsPerHour_mean'));
fprintf('Event detection rate             : Static %.3f -> Feedback %.3f\n', ...
    g33("Attack | Static", 'EventDetectionRate_mean'), g33("Attack | Feedback", 'EventDetectionRate_mean'));
fprintf('DII attack rows : NoDefense %.4f | Static %.4f | Feedback %.4f\n', ...
    g33("Attack | NoDefense", 'DII_Attack_mean'), g33("Attack | Static", 'DII_Attack_mean'), ...
    g33("Attack | Feedback", 'DII_Attack_mean'));
fprintf('DII normal rows : NoDefense %.4f | Static %.4f | Feedback %.4f\n', ...
    g33("Attack | NoDefense", 'DII_Normal_mean'), g33("Attack | Static", 'DII_Normal_mean'), ...
    g33("Attack | Feedback", 'DII_Normal_mean'));
fprintf('Grid frequency deviation from clean operation (RMSE / max, mHz):\n');
fprintf('   NoDefense %.2f / %.1f | Static %.2f / %.1f | Feedback %.2f / %.1f\n', ...
    g33("Attack | NoDefense", 'FreqDevRMSE_mHz_mean'), g33("Attack | NoDefense", 'FreqDevMax_mHz_mean'), ...
    g33("Attack | Static", 'FreqDevRMSE_mHz_mean'), g33("Attack | Static", 'FreqDevMax_mHz_mean'), ...
    g33("Attack | Feedback", 'FreqDevRMSE_mHz_mean'), g33("Attack | Feedback", 'FreqDevMax_mHz_mean'));
fprintf('Wrong BESS energy (pu*s): NoDefense %.2f | Static %.2f | Feedback %.2f\n', ...
    g33("Attack | NoDefense", 'BESSEnergyError_puS_mean'), g33("Attack | Static", 'BESSEnergyError_puS_mean'), ...
    g33("Attack | Feedback", 'BESSEnergyError_puS_mean'));
disp(['Note: plant parameters, BESS rules and attacks are assumed/synthetic; ' ...
      'the physical loop is simulated on top of recorded PMU data.']);

%% 33.4 FIGURES
cNo = [0.850 0.325 0.098];  cSt = [0.600 0.600 0.600];  cFb = [0.000 0.447 0.741];

if exSaved33 && all(isfield(ex33, {'NoDefense','Static','Feedback'}))
    Nx = numel(ex33.ref.fGrid);
    tt = (1:Nx)' * ex33.Ts;
    fig33 = figure('Color', 'w', 'Position', [60 40 1150 980]);

    ax = subplot(5,1,1);
    plot(tt, 1000*(ex33.NoDefense.fGrid - ex33.ref.fGrid), 'Color', cNo); hold on;
    plot(tt, 1000*(ex33.Static.fGrid - ex33.ref.fGrid), 'Color', cSt);
    plot(tt, 1000*(ex33.Feedback.fGrid - ex33.ref.fGrid), 'Color', cFb, 'LineWidth', 1.1);
    hold off; grid on; ylabel({'Grid f deviation','vs clean (mHz)'});
    legend('No defense', 'Static', 'Three-layer feedback', 'Location', 'eastoutside');
    title(sprintf('Physical loop: %s, seed %d (shaded = attack, evaluation only)', ...
        ex33.file, ex33.seed), 'Interpreter', 'none');
    shadeRuns(ax, tt, ex33.y);

    ax = subplot(5,1,2);
    plot(tt, ex33.ref.Pact, 'k'); hold on;
    plot(tt, ex33.NoDefense.Pact, 'Color', cNo);
    plot(tt, ex33.Feedback.Pact, 'Color', cFb);
    hold off; grid on; ylabel({'BESS power','P_{act} (pu)'});
    legend('Clean operation', 'No defense', 'Feedback', 'Location', 'eastoutside');
    title('Edge \rightarrow Device: dispatch command actuated by the BESS');
    shadeRuns(ax, tt, ex33.y);

    ax = subplot(5,1,3);
    stairs(tt, double(ex33.Static.concern), 'Color', cSt); hold on;
    stairs(tt, 1.15*double(ex33.Feedback.concern), 'Color', cFb);
    stairs(tt, 1.3*double(any(ex33.Feedback.quar, 2)), 'Color', [0.49 0.18 0.56]);
    stairs(tt, 1.45*double(ex33.Feedback.safe), 'Color', [0.47 0.67 0.19]);
    hold off; grid on; ylim([-0.1 1.65]);
    legend('Alarm: static', 'Alarm: feedback', 'Quarantine (edge)', ...
        'Safe mode (device)', 'Location', 'eastoutside');
    title('Edge: integrity alarm, group quarantine and device safe mode');
    shadeRuns(ax, tt, ex33.y);

    subplot(5,1,4);
    Fx = ex33.Feedback.FAC;  nSx = size(Fx, 2) - 4;
    plot(tt, mean(Fx(:, 1:nSx), 2), 'LineWidth', 1.1); hold on;
    plot(tt, Fx(:, nSx+1)); plot(tt, Fx(:, nSx+2)); plot(tt, Fx(:, nSx+4));
    hold off; grid on; ylabel({'Threshold factor','(1 = commissioning)'});
    legend('Statistical (mean)', 'Cross-PMU f', 'Cross-PMU V', 'Unbalance', 'Location', 'eastoutside');
    title('Cloud \rightarrow Edge: threshold factors received by the edge');

    subplot(5,1,5);
    stairs(tt, double(any(ex33.Feedback.qual, 2)), 'Color', [0.3 0.3 0.3]); hold on;
    stairs(tt, 1.15*double(ex33.Feedback.riskRow), 'Color', cNo);
    hold off; grid on; ylim([-0.1 1.4]); xlabel('Time (s)');
    legend('Device quality flag', 'Cloud risk = high', 'Location', 'eastoutside');
    title('Device \rightarrow Edge quality flags and Cloud risk level');

    saveFig(fig33, fullfile(figDir33, 'Fig8_ThreeLayerFeedback_Example'));
    safeSave(fig33, fullfile(c3.outFolder, 'Step33_Example.png'));   % [FIX]
    close(fig33);
end

fig34 = figure('Color', 'w', 'Position', [100 100 1150 380]);
kA = ["Attack | NoDefense", "Attack | Static", "Attack | Feedback"];

subplot(1,3,1);
vA = arrayfun(@(k) g33(k, 'DII_Attack_mean'), kA);
b = bar(categorical(["No defense","Static","Feedback"], ["No defense","Static","Feedback"]), vA);
b.FaceColor = 'flat'; b.CData = [cNo; cSt; cFb];
grid on; title('DII under attack');
if any(isfinite(vA)), ylim([max(0, min(vA) - 0.05) 1]); end

subplot(1,3,2);
vF = [g33("Clean | Static", 'FalseAlarmsPerHour_mean'), g33("Clean | Feedback", 'FalseAlarmsPerHour_mean'); ...
      g33("Attack | Static", 'FalseAlarmsPerHour_mean'), g33("Attack | Feedback", 'FalseAlarmsPerHour_mean')];
b = bar(categorical(["Clean files","Attacked files"], ["Clean files","Attacked files"]), vF);
b(1).FaceColor = cSt; b(2).FaceColor = cFb;
grid on; legend('Static', 'Feedback', 'Location', 'southoutside'); title('False alarm events per hour');

subplot(1,3,3);
vP = arrayfun(@(k) g33(k, 'FreqDevRMSE_mHz_mean'), kA);
b = bar(categorical(["No defense","Static","Feedback"], ["No defense","Static","Feedback"]), vP);
b.FaceColor = 'flat'; b.CData = [cNo; cSt; cFb];
grid on; title('Grid frequency deviation (RMSE, mHz)');

saveFig(fig34, fullfile(figDir33, 'Fig9_ThreeLayerFeedback_Summary'));
safeSave(fig34, fullfile(c3.outFolder, 'Step33_Summary.png'));   % [FIX]
close(fig34);

fprintf('Results saved in:\n%s\n', c3.outFolder);
disp('STEP 33 COMPLETED.');


%% =====================================================================
%                          LOCAL FUNCTIONS
%  (keep this section at the VERY END of the .m file)
%% =====================================================================

function T = readPMU(path)
T = readtable(path, 'VariableNamingRule', 'preserve');
end

function v = cfgGet(cfg, name, default)
% [v5] Field of cfg, or a default if it is missing (older saved cfg).
if isfield(cfg, name), v = cfg.(name); else, v = default; end
end

function x = getCol(T, name)
if ismember(name, T.Properties.VariableNames)
    v = T.(name);
    if isnumeric(v) || islogical(v)
        x = double(v(:));
    else
        x = str2double(string(v(:)));
    end
else
    x = nan(height(T), 1);
end
end

function X = loadSignals(T, names)
X = nan(height(T), numel(names));
for j = 1:numel(names)
    X(:,j) = getCol(T, names{j});
end
end

function P = peerMatrix(T, names, ref, isFreq, cfg)
% [v5] Peer channels with ROW-LEVEL plausibility: values that cannot be
% a healthy measurement of the same grid are set to NaN on that row.
%   isFreq = true : |peer f - BESS f| > cfg.peerFreqTolHz  -> NaN
%   isFreq = false: peer V outside cfg.peerVoltRange x BESS V -> NaN
P = loadSignals(T, names);
if isempty(names), return; end
ref = ref(:);
if isFreq
    bad = abs(P - ref) > cfgGet(cfg, 'peerFreqTolHz', 1);
else
    vr = cfgGet(cfg, 'peerVoltRange', [0.5 1.5]);
    bad = P < vr(1) .* ref | P > vr(2) .* ref;
end
P(bad) = NaN;
end

function x = maskPeerCol(x, name, c, fB, vB, cfg)
% [v5] Same row-level plausibility for one peer column.
x = x(:);
if ismember(name, c.peerFreq)
    bad = abs(x - fB(:)) > cfgGet(cfg, 'peerFreqTolHz', 1);
elseif ismember(name, c.peerVolt)
    vr = cfgGet(cfg, 'peerVoltRange', [0.5 1.5]);
    bad = x < vr(1) .* vB(:) | x > vr(2) .* vB(:);
else
    return;
end
x(bad) = NaN;
end

function Ts = estimateTs(T)
Ts = NaN;
i = find(strcmpi(T.Properties.VariableNames, 'Time'), 1);
if isempty(i), return; end
t = T{:, i};
if isdatetime(t) || isduration(t)
    d = seconds(diff(t));
elseif isnumeric(t)
    d = diff(double(t));
else
    return;
end
d = d(isfinite(d) & d > 0);
if ~isempty(d), Ts = median(d); end
end

function b = causalMedian(x, W)
% Median of the current and previous W samples (no future data).
b = movmedian(x, [W 0], 'omitnan');
end

function s = robustScaleFn(v)
v = v(isfinite(v));
if numel(v) < 10, s = NaN; return; end
s = 1.4826 * median(abs(v - median(v)));
if ~(s > 0), s = std(v); end
if ~(s > 0), s = eps; end
end

function q = prctileNoTbx(v, p)
% Percentile without the Statistics Toolbox.
v = sort(v(isfinite(v)));
if isempty(v), q = NaN; return; end
pos = 1 + (numel(v) - 1) * p / 100;
lo = floor(pos); hi = ceil(pos);
q = v(lo) + (pos - lo) * (v(hi) - v(lo));
end

function v = rowMean(A)
if size(A,2) == 0
    v = nan(size(A,1), 1);
else
    v = mean(A, 2, 'omitnan');
end
end

function v = rowMax(A)
if size(A,2) == 0
    v = nan(size(A,1), 1);
else
    v = max(A, [], 2);
end
end

function u = vufCalc(V3)
% Three-phase voltage unbalance: (max - min) / mean of phase magnitudes.
N = size(V3,1);
if size(V3,2) < 2, u = nan(N,1); return; end
av = mean(V3, 2, 'omitnan');
u = (max(V3, [], 2) - min(V3, [], 2)) ./ av;
u(sum(isfinite(V3), 2) < 2 | ~(av > 0)) = NaN;
end

function e = currentCM(Z, cal, cfg)
% [v8] Common-mode current energy: rolling RMS (causal, cfg.iCMwin rows)
% of the mean of the three normalised phase-current residuals.
% Independent phase noise averages down by ~sqrt(3); an attack on the
% current group adds coherently. The RMS turns an oscillating burst
% into a steady level, so it survives the K-of-M persistence rule.
N = size(Z, 1);
if isempty(cal.idxI), e = nan(N,1); return; end
m = mean(Z(:, cal.idxI), 2, 'omitnan');
w = max(1, cfgGet(cfg, 'iCMwin', 10));
e = sqrt(movmean(m.^2, [w-1 0], 'omitnan'));
end

function e = voltageCM(Z, cal, cfg)
% [v13] (36) Common-mode voltage energy: causal rolling RMS (cfg.vCMwin
% rows) of the mean of the three normalised phase-voltage residuals.
N = size(Z, 1);
if isempty(cal.idxV) || ~cfgGet(cfg, 'useVoltCM', false), e = nan(N,1); return; end
m = mean(Z(:, cal.idxV), 2, 'omitnan');
w = max(1, round(cfgGet(cfg, 'vCMwin', 40)));
e = sqrt(movmean(m.^2, [w-1 0], 'omitnan'));
end

function y = persistRule(x, K, M)
% Causal K-of-M persistence.
y = movsum(double(x(:)), [M-1 0]) >= K;
end

function det = runDetector(T, cal, cfg)
% Oracle-free integrity detector: uses ONLY the measurements in T.
% [v12] (30) Optional second pass with a GATED causal baseline: rows with
%       raw evidence in pass 1 are left out of the causal medians and the
%       cross-PMU offsets, so a long or gradual attack cannot drag the
%       baseline with it. Gates are causal and at most cfg.gateMaxSec long.
N  = height(T);
X  = loadSignals(T, cal.sig);
fB = X(:, cal.idxF);
vB = rowMean(X(:, cal.idxV));

% (5) Replay detection with UNKNOWN lag (baseline-free: computed once)
replayFlag = replayDetect(X(:, cal.replayIdx), cal.localScale(cal.replayIdx), cfg);

% (6) Peer disturbance: is the grid itself disturbed? (computed once)
%     [v5] implausible peer rows are ignored (a tripped peer is not a
%     "grid disturbance").
peerDisturb = peerDisturbance(T, cal, cfg, fB, vB);

det = detectorCore(T, X, cal, cfg, replayFlag, peerDisturb, []);
det.gate = false(N, 1);

if cfgGet(cfg, 'useGatedBaseline', false)
    [~, ~, ~, pe1, F1] = fuseFlags(det, cfg.minFlaggedStat, cfg.persistK, ...
        cfg.persistM, cfg.thrScale);
    raw = (F1.rawStat | F1.crossFlag | F1.crossVFlag | F1.vufFlag | F1.replayFlag | ...
           F1.biasF | F1.biasV | F1.angFFlag | F1.cufFlag) & ~pe1;
    gate = movmax(double(raw), [cfg.persistM 0]) > 0;              % causal
    gate = limitRuns(gate, max(1, round(cfgGet(cfg, 'gateMaxSec', 3) / cal.Ts)));
    Zb = det.Zfix;  cb = det.crossRes;  vb = det.vRes;             % [v14] fixed scale
    det = detectorCore(T, X, cal, cfg, replayFlag, peerDisturb, gate);
    det.gate = gate;
else
    Zb = det.Zfix;  cb = det.crossRes;  vb = det.vRes;             % [v14]
end
% Ungated residuals, used ONLY by the related-paper baselines (fair test)
det.Zb = Zb;  det.crossResB = cb;  det.vResB = vb;

[concern, statOnly, physOnly, physicalEvent, F] = fuseFlags(det, ...
    cfg.minFlaggedStat, cfg.persistK, cfg.persistM, cfg.thrScale);

cls = repmat("Normal", N, 1);
cls(physicalEvent) = "Physical_Event";
cls(concern)       = "Cyber_Integrity_Concern";
cls(det.insuff)    = "Insufficient_Data";

det.flags = F;
det.statCount = F.statCount;
det.crossFlag = F.crossFlag;
det.crossVFlag = F.crossVFlag;
det.rocofFlag = F.rocofFlag;
det.vufFlag = F.vufFlag;
det.iCMFlag = F.iCMFlag;                                           % [v8]
det.biasFFlag = F.biasF;                                           % [v9]
det.biasVFlag = F.biasV;                                           % [v9]
det.angFFlag = F.angFFlag;                                         % [v12]
det.cufFlag = F.cufFlag;                                           % [v12]
det.vCMFlag = F.vCMFlag;                                           % [v13]
det.physicalEvent = physicalEvent;
det.concern = concern;
det.statOnly = statOnly;
det.physOnly = physOnly;
det.class = cls;
end

function det = detectorCore(T, X, cal, cfg, replayFlag, peerDisturb, gate)
% [v12] All baseline-dependent features of the detector. gate = [] gives
% the plain causal baseline (v11); a logical gate leaves those rows out.
N  = height(T);
nS = numel(cal.sig);
avail = isfinite(X);

% (1) Causal robust statistical residual (in local-noise units)
Z = nan(N, nS);  Zfix = nan(N, nS);
for j = 1:nS
    rj = X(:,j) - gatedMedian(X(:,j), cfg.W, gate);
    Zfix(:,j) = rj ./ cal.localScale(j);                    % v13 fixed scale
    Z(:,j)    = normRes(rj, j, cal, cfg, gate);             % [v14] (38)
end

% (2) Cross-PMU frequency consistency
fB = X(:, cal.idxF);
[fPeer, crossOff, crossRes] = crossFreqResidual(T, fB, cal, cfg, gate);

% (2b) Cross-PMU voltage consistency (Ohm's-law term only if fitted)
[vPeer, vOff, vRes, iRes] = crossVoltResidual(T, X, cal, cfg, gate);

% (3) ROCOF physical-limit check
rocofAbs = abs([NaN; diff(fB)] / cal.Ts);

% (4) Three-phase voltage-unbalance consistency
vuf    = vufCalc(X(:, cal.idxV));
vufRes = vuf - gatedMedian(vuf, cfg.W, gate);

% (4b) [v8] Common-mode current energy
iCM = currentCM(Z, cal, cfg);
iCMThr = Inf;
if isfield(cal, 'iCMThr'), iCMThr = cal.iCMThr; end

% (4b') [v13] (36) Common-mode voltage energy
vCM = voltageCM(Z, cal, cfg);
vCMThr = Inf;
if isfield(cal, 'vCMThr'), vCMThr = cal.vCMThr; end

% (4c) [v12] (28) Three-phase current unbalance
cufRes = nan(N,1);  cufThr = Inf;
if cfgGet(cfg, 'useCurUnbalance', false) && numel(cal.idxI) >= 2
    cuf    = vufCalc(X(:, cal.idxI));
    cufRes = cuf - gatedMedian(cuf, cfg.W, gate);
    if isfield(cal, 'cufThr'), cufThr = cal.cufThr; end
end

% (4d) [v12] (26) Reported vs angle-derived BESS frequency (single PMU)
angRes = nan(N,1);  angThr = Inf;
if isfield(cal, 'angCols') && ~isempty(cal.angCols)
    angRes = angleResidual(fB, angleFreq(T, cal, cfg), cfg, gate);
    if isfield(cal, 'angThr'), angThr = cal.angThr; end
end

% [v6] Smoothed peer values, used only for substitution (mitigation)
nSm = max(1, cfgGet(cfg, 'peerSmoothRows', 1));
fPeerS = movmean(fPeer, [nSm-1 0], 'omitnan');
vPeerS = movmean(vPeer, [nSm-1 0], 'omitnan');

% (7) [v9] Sustained-bias check ([v12] leaky CUSUM or moving average)
biasF = nan(N,1);  biasV = nan(N,1);
biasFThr = Inf;    biasVThr = Inf;
if cfgGet(cfg, 'useBiasCheck', false)
    [biasF, biasV] = biasStats(crossRes, vRes, cal, cfg);
    if isfield(cal, 'biasFThr'), biasFThr = cal.biasFThr; end
    if isfield(cal, 'biasVThr'), biasVThr = cal.biasVThr; end
end

% (8) [v9] Disturbance-aware factor for the cross-PMU thresholds
nHoldD   = max(0, round(cfgGet(cfg, 'distHoldSec', 0) / cal.Ts));
distHold = movmax(double(peerDisturb), [nHoldD 0]) > 0;
dfac     = 1 + (max(1, cfgGet(cfg, 'distThrFactor', 1)) - 1) * double(distHold);

det = struct('X', X, 'fB', fB, 'fPeer', fPeer, 'crossOff', crossOff, ...
    'biasF', biasF, 'biasV', biasV, 'biasFThr', biasFThr, 'biasVThr', biasVThr, ... % [v9]
    'dfac', dfac, 'lam', cfg.thrScale, ...                             % [v9]
    'mitClamp', logical(cfgGet(cfg, 'mitClamp', false)), ...          % [v9]
    'mitFast', logical(cfgGet(cfg, 'mitFast', false)), ...            % [v9]
    'mitHoldRows', max(0, round(cfgGet(cfg, 'mitHoldSec', 0) / cal.Ts)), ... % [v9]
    'mitWholePMU', logical(cfgGet(cfg, 'mitWholePMU', false)), ...    % [v9]
    'idxI', cal.idxI, 'curFac', cfgGet(cfg, 'curThrFactor', 1), ...    % [v11]
    'fPeerS', fPeerS, 'vPeerS', vPeerS, ...
    'vPeer', vPeer, 'vOff', vOff, 'iRes', iRes, 'ohmB', cal.ohmB, ...
    'peerAvail', isfinite(fPeer), 'peerDisturb', peerDisturb, ...
    'Z', Z, 'Zfix', Zfix, 'crossRes', crossRes, 'vRes', vRes, 'rocofAbs', rocofAbs, ...
    'vufRes', vufRes, 'replayFlag', replayFlag, ...
    'iCM', iCM, 'iCMThr', iCMThr, ...                               % [v8]
    'vCM', vCM, 'vCMThr', vCMThr, ...                               % [v13]
    'angRes', angRes, 'angThr', angThr, ...                         % [v12]
    'cufRes', cufRes, 'cufThr', cufThr, ...                         % [v12]
    'zThr', cal.zThr, 'crossThr', cal.crossThr, 'crossVThr', cal.crossVThr, ...
    'rocofThr', cal.rocofThr, 'vufThr', cal.vufThr, ...
    'statStrong', cfgGet(cfg, 'statStrongFactor', 2), ...          % [v5]
    'fusionMode', char(cfgGet(cfg, 'fusionMode', 'Full')), ...      % [v7]
    'insuff', sum(avail, 2) < 2);
end

function pd = peerDisturbance(T, cal, cfg, fB, vB)
% Peer PMUs show a real grid disturbance (implausible peer rows ignored).
N = height(T);
pd = false(N,1);
for p = 1:numel(cal.peerNames)
    x  = maskPeerCol(getCol(T, cal.peerNames{p}), cal.peerNames{p}, cal, fB, vB, cfg);
    zp = (x - causalMedian(x, cfg.W)) ./ cal.peerScale(p);
    pd = pd | (abs(zp) > cal.peerThr(p));
end
end

function [concern, statOnly, physOnly, physEvt, F] = fuseFlags(det, minFlag, K, M, lam)
% Decision fusion used by the detector, Step 24B and Step 29.
% lam scales every threshold (chosen on calibration files).
% [v5] Voting rule for the statistical layer: it counts as evidence only
%      with >= max(minFlag,2) flagged signals, or >= minFlag flagged
%      signals of which one exceeds statStrong x its threshold.
% [v8] The common-mode current check (three-phase evidence) also counts
%      as statistical evidence.
if nargin < 5, lam = 1; end
ss = 2;
if isfield(det, 'statStrong'), ss = det.statStrong; end
dfac = 1;                                                          % [v9] (19)
if isfield(det, 'dfac'), dfac = det.dfac; end

% [v11] (24) current channels use thresholds x curFac
cf = 1; if isfield(det, 'curFac'), cf = det.curFac; end
zthr = det.zThr * lam;
if cf ~= 1 && isfield(det, 'idxI') && ~isempty(det.idxI)
    zthr(:, det.idxI) = zthr(:, det.idxI) * cf;
end
zr = abs(det.Z) ./ zthr;                        % 1 = at threshold
F.statFlag   = zr > 1;
F.statCount  = sum(F.statFlag, 2);
strong       = max(zr, [], 2) > ss;             % max ignores NaN
F.rawStat    = (F.statCount >= max(minFlag, 2)) | ...
               (F.statCount >= minFlag & strong);
F.crossFlag  = abs(det.crossRes) > det.crossThr .* lam .* dfac;   % [v9] dfac
F.crossVFlag = abs(det.vRes) > det.crossVThr .* lam .* dfac;      % [v9] dfac
F.rocofFlag  = det.rocofAbs > det.rocofThr * lam;

% [v9] (18) Sustained-bias flags (peer-referenced -> physics layer)
F.biasF = false(size(F.crossFlag));
F.biasV = false(size(F.crossFlag));
if isfield(det, 'biasF')
    F.biasF = abs(det.biasF) > det.biasFThr .* lam .* dfac;
    F.biasV = abs(det.biasV) > det.biasVThr .* lam .* dfac;
end
F.vufFlag    = abs(det.vufRes) > det.vufThr * lam;
F.replayFlag = det.replayFlag;

% [v12] (26) angle-derived frequency, (28) current unbalance (physics layer)
F.angFFlag = false(size(F.vufFlag));
F.cufFlag  = false(size(F.vufFlag));
if isfield(det, 'angRes')
    F.angFFlag = abs(det.angRes) > det.angThr * lam;
end
if isfield(det, 'cufRes')
    F.cufFlag = abs(det.cufRes) > det.cufThr * lam * cf;
end

F.iCMFlag = false(size(F.vufFlag));                                % [v8]
if isfield(det, 'iCM')
    F.iCMFlag = det.iCM > det.iCMThr * lam * cf;                  % [v11] cf
end
F.vCMFlag = false(size(F.vufFlag));                                % [v13] (36)
if isfield(det, 'vCM')
    F.vCMFlag = det.vCM > det.vCMThr * lam;
end
F.rawStat = F.rawStat | F.iCMFlag | F.vCMFlag;

rawStat   = F.rawStat;
localAnom = rawStat | F.rocofFlag | F.vufFlag | F.cufFlag;         % [v12]
physFlag  = F.crossFlag | F.crossVFlag | F.rocofFlag | F.vufFlag | F.replayFlag | ...
            F.biasF | F.biasV | F.angFFlag | F.cufFlag;            % [v9] [v12]
% Anomaly also seen by peers and consistent with them = physical event
% ([v12] a real event keeps reported f and angle-derived f consistent)
physEvt   = localAnom & det.peerDisturb & ~F.crossFlag & ~F.crossVFlag & ~F.replayFlag & ...
            ~F.biasF & ~F.biasV & ~F.angFFlag;                     % [v9] [v12]

concern  = persistRule((rawStat | physFlag) & ~physEvt, K, M);
statOnly = persistRule(rawStat, K, M);
physOnly = persistRule(physFlag & ~physEvt, K, M);

concern(det.insuff) = false;
statOnly(det.insuff) = false;
physOnly(det.insuff) = false;

% [v7] Fusion rule selected in Step 24B
if isfield(det, 'fusionMode') && strcmpi(char(det.fusionMode), 'PhysicsOnly')
    concern = physOnly;
end
end

function [rate, faH] = opStats(cDet, cFA, cEv, cHrs, sel, d)
% [v7] Pooled event detection rate and false alarms/hour of every grid
% setting over the selected files, for fusion design d.
rate = squeeze(sum(cDet(sel,:,d), 1))' ./ max(sum(cEv(sel)), 1);
faH  = squeeze(sum(cFA(sel,:,d), 1))' ./ max(sum(cHrs(sel)), eps);
end

function [best, ok] = pickOperatingPoint(rate, faH, maxFA, relax)
% [v7] Operating-point rule (same as v6.1): best detection among settings
% meeting maxFA; if none does, best detection within relax x the lowest
% achievable alarm rate. Ties -> fewer false alarms.
ok = faH <= maxFA;
if any(ok)
    cand = find(ok);
else
    cand = find(faH <= relax * min(faH));
end
[~, b] = max(rate(cand) - 1e-6*faH(cand));
best = cand(b);
end

function [fPeer, crossOff, crossRes] = crossFreqResidual(T, fB, cal, cfg, gate)
% BESS frequency minus median peer frequency, around a causal offset.
% [v5] Peers are checked row by row (peerMatrix).
% [v12] Optional gate: gated rows do not update the offset.
if nargin < 5, gate = []; end
N = height(T);
if isempty(cal.peerFreq)
    fPeer = nan(N,1); crossOff = zeros(N,1); crossRes = nan(N,1);
    return;
end
fPeer = median(peerMatrix(T, cal.peerFreq, fB, true, cfg), 2, 'omitnan');
rc = fB - fPeer;
crossOff = gatedMedian(rc, cfg.Wcross, gate);
crossRes = rc - crossOff;
end

function [vPeer, vOff, vRes, iRes, vRaw] = crossVoltResidual(T, X, cal, cfg, gate)
% Mean BESS phase voltage minus median peer-bus voltage, around a causal
% offset (vRaw), with the Ohm's-law term vRes = vRaw - b*iRes.
% [v5] Shorter offset window (cfg.WcrossV): the BESS-to-peer voltage
%      offset moves with every BESS dispatch step. Peers are checked
%      row by row (peerMatrix).
% [v12] Optional gate: gated rows do not update the offsets.
if nargin < 5, gate = []; end
N = height(T);
Wv = cfgGet(cfg, 'WcrossV', cfg.Wcross);
iB = rowMean(X(:, cal.idxI));
iRes = iB - gatedMedian(iB, Wv, gate);
if isempty(cal.peerVolt) || isempty(cal.idxV)
    vPeer = nan(N,1); vOff = zeros(N,1); vRes = nan(N,1); vRaw = nan(N,1);
    return;
end
vB = rowMean(X(:, cal.idxV));
vPeer = median(peerMatrix(T, cal.peerVolt, vB, false, cfg), 2, 'omitnan');
rv = vB - vPeer;
vOff = gatedMedian(rv, Wv, gate);
vRaw = rv - vOff;

b = 0;
if isfield(cal, 'ohmB') && isfinite(cal.ohmB), b = cal.ohmB; end
iTerm = b * iRes;
iTerm(~isfinite(iTerm)) = 0;
vRes = vRaw - iTerm;
end

function [b, r] = fitOhm(vRaw, iRes, cfg)
% Least-squares b in vRaw = b*iRes on clean calibration rows; used only
% when the physical relation is clearly present.
k = isfinite(vRaw) & isfinite(iRes);
b = 0; r = 0;
if nnz(k) < 50, return; end
v = vRaw(k); i = iRes(k);
if std(i) <= 0 || std(v) <= 0, return; end
cc = corrcoef(v, i);
r = cc(1,2);
if abs(r) >= cfg.ohmMinCorr
    b = (i' * v) / (i' * i);
end
end

function thr = thresholdFrom(v, cfg, fallback)
% Robust threshold from clean calibration residuals.
v = v(isfinite(v));
if numel(v) < 50
    thr = fallback;
    return;
end
thr = max(cfg.zMin * robustScaleFn(v), prctileNoTbx(abs(v), cfg.calibQuant));
end

function c = filterPeers(T, c, cfg)
% Keep only peers that are online in THIS file (judged on its first
% cfg.calibRows rows): frequency within 1 Hz of BESS, voltage above
% 50 % of the BESS voltage level, and at least 50 % valid samples.
n = min(cfg.calibRows, height(T));
X = loadSignals(T, c.sig);
refF = median(X(1:n, c.idxF), 'omitnan');
refV = median(reshape(X(1:n, c.idxV), [], 1), 'omitnan');

okF = false(1, numel(c.peerFreq));
for p = 1:numel(c.peerFreq)
    x = getCol(T, c.peerFreq{p}); x = x(1:n);
    okF(p) = mean(isfinite(x)) >= 0.5 && abs(median(x, 'omitnan') - refF) < 1;
end

okV = false(1, numel(c.peerVolt));
for p = 1:numel(c.peerVolt)
    x = getCol(T, c.peerVolt{p}); x = x(1:n);
    okV(p) = mean(isfinite(x)) >= 0.5 && median(x, 'omitnan') > 0.5 * refV;
end

keepNames = [c.peerFreq(okF), c.peerVolt(okV)];
keep = ismember(c.peerNames, keepNames);
c.peerFreq  = c.peerFreq(okF);
c.peerVolt  = c.peerVolt(okV);
c.peerNames = c.peerNames(keep);
c.peerScale = c.peerScale(keep);
c.peerThr   = c.peerThr(keep);
end

function c = fileCalibration(T, calG, cfg)
% Per-file (commissioning) calibration on rows 1..cfg.calibRows.
c = filterPeers(T, calG, cfg);
if ~isfield(c, 'iCMThr'), c.iCMThr = Inf; end                     % [v8]
if ~isfield(c, 'biasFThr'), c.biasFThr = Inf; end                 % [v9]
if ~isfield(c, 'biasVThr'), c.biasVThr = Inf; end                 % [v9]
if ~isfield(c, 'angThr'), c.angThr = Inf; end                     % [v12]
if ~isfield(c, 'cufThr'), c.cufThr = Inf; end                     % [v12]
if ~isfield(c, 'angCols'), c.angCols = {}; end                    % [v12]
if ~isfield(c, 'crossResScale'), c.crossResScale = NaN; end       % [v12]
if ~isfield(c, 'vResScale'), c.vResScale = NaN; end               % [v12]
if ~isfield(c, 'vCMThr'), c.vCMThr = Inf; end                     % [v13]
if ~strcmpi(cfg.calibMode, 'perFile')
    return;
end

n = min(cfg.calibRows, height(T));
X = loadSignals(T, c.sig);

for j = 1:numel(c.sig)
    res = X(:,j) - causalMedian(X(:,j), cfg.W);
    v = res(1:n); v = v(isfinite(v));
    if numel(v) >= 50
        s = robustScaleFn(v);
        c.localScale(j) = s;
        zj = normRes(res, j, c, cfg);                       % [v14] (38)
        zj = zj(1:n); zj = zj(isfinite(zj));
        c.zThr(j) = max(cfg.zMin, prctileNoTbx(abs(zj), cfg.calibQuant));
    end
end

fB = X(:, c.idxF);
vB = rowMean(X(:, c.idxV));                                    % [v5]
[~, ~, crossRes] = crossFreqResidual(T, fB, c, cfg);
c.crossThr = thresholdFrom(crossRes(1:n), cfg, c.crossThr);

[~, ~, ~, iRes, vRaw] = crossVoltResidual(T, X, c, cfg);
[bF, rF] = fitOhm(vRaw(1:n), iRes(1:n), cfg);
if abs(rF) >= cfg.ohmMinCorr
    c.ohmB = bF;
end
iTerm = c.ohmB * iRes; iTerm(~isfinite(iTerm)) = 0;
vRes = vRaw - iTerm;
c.crossVThr = thresholdFrom(vRes(1:n), cfg, c.crossVThr);
s = robustScaleFn(crossRes(1:n)); if isfinite(s), c.crossResScale = s; end   % [v12] (29)
s = robustScaleFn(vRes(1:n));     if isfinite(s), c.vResScale = s; end

df = [NaN; diff(fB)] / c.Ts;
v = df(1:n); v = v(isfinite(v));
if numel(v) >= 50
    c.rocofThr = max(cfg.zMin * robustScaleFn(v), ...
        cfg.rocofFactor * prctileNoTbx(abs(v), cfg.rocofQuant));
end

vuf = vufCalc(X(:, c.idxV));
vufRes = vuf - causalMedian(vuf, cfg.W);
c.vufThr = thresholdFrom(vufRes(1:n), cfg, c.vufThr);

% [v12] (26) angle-derived frequency, (28) current unbalance for this file
if ~isempty(c.angCols)
    angRes = angleResidual(fB, angleFreq(T, c, cfg), cfg);
    c.angThr = thresholdFrom(angRes(1:n), cfg, c.angThr);
    s = robustScaleFn(angRes(1:n)); if isfinite(s), c.angResScale = s; end
end
if cfgGet(cfg, 'useCurUnbalance', false) && numel(c.idxI) >= 2
    cuf = vufCalc(X(:, c.idxI));
    cufRes = cuf - causalMedian(cuf, cfg.W);
    c.cufThr = thresholdFrom(cufRes(1:n), cfg, c.cufThr);
end

% [v8] Common-mode current threshold for this file
Zc = nan(size(X));
for j = c.idxI(:)'
    Zc(:,j) = normRes(X(:,j) - causalMedian(X(:,j), cfg.W), j, c, cfg);   % [v14]
end
eI = currentCM(Zc, c, cfg);
c.iCMThr = thresholdFrom(eI(1:n), cfg, c.iCMThr);

% [v13] (36) Common-mode voltage threshold for this file
if cfgGet(cfg, 'useVoltCM', false) && ~isempty(c.idxV)
    Zv = nan(size(X));
    for j = c.idxV(:)'
        Zv(:,j) = normRes(X(:,j) - causalMedian(X(:,j), cfg.W), j, c, cfg);   % [v14]
    end
    eV = voltageCM(Zv, c, cfg);
    c.vCMThr = thresholdFrom(eV(1:n), cfg, c.vCMThr);
end

% [v9] Sustained-bias thresholds for this file (uses this file's Ohm term)
[c.biasFThr, c.biasVThr] = biasThresholds(T, c, cfg);

for p = 1:numel(c.peerNames)
    x = maskPeerCol(getCol(T, c.peerNames{p}), c.peerNames{p}, c, fB, vB, cfg); % [v5]
    res = x - causalMedian(x, cfg.W);
    v = res(1:n); v = v(isfinite(v));
    if numel(v) >= 50
        s = robustScaleFn(v);
        c.peerScale(p) = s;
        c.peerThr(p) = max(cfg.zMin, prctileNoTbx(abs(v)/s, cfg.calibQuant));
    end
end

% [v6] Threshold floor from the calibration files (computed in Step 24)
if isfield(calG, 'floor')
    for j = 1:numel(c.sig)
        if isfinite(calG.floor.zAbs(j)) && c.localScale(j) > 0 && ...
                c.zThr(j) * c.localScale(j) < calG.floor.zAbs(j)
            c.zThr(j) = calG.floor.zAbs(j) / c.localScale(j);
        end
    end
    c.crossThr  = floorMax(c.crossThr,  calG.floor.cross);
    c.crossVThr = floorMax(c.crossVThr, calG.floor.crossV);
    c.rocofThr  = floorMax(c.rocofThr,  calG.floor.rocof);
    c.vufThr    = floorMax(c.vufThr,    calG.floor.vuf);
    if isfield(calG.floor, 'iCM')                                  % [v8]
        c.iCMThr = floorMax(c.iCMThr, calG.floor.iCM);
    end
    if isfield(calG.floor, 'vCM')                                  % [v13]
        c.vCMThr = floorMax(c.vCMThr, calG.floor.vCM);
    end
    if isfield(calG.floor, 'biasF')                                % [v9]
        c.biasFThr = floorMax(c.biasFThr, calG.floor.biasF);
        c.biasVThr = floorMax(c.biasVThr, calG.floor.biasV);
    end
    if isfield(calG.floor, 'ang')                                  % [v12]
        c.angThr = floorMax(c.angThr, calG.floor.ang);
        c.cufThr = floorMax(c.cufThr, calG.floor.cuf);
    end
end
end

function [tF, tV] = biasThresholds(T, c, cfg)
% [v9] Thresholds of the sustained-bias check from the clean
% commissioning rows 1..cfg.calibRows of this file.
% [v12] (29) same statistic as the detector (CUSUM or moving average).
n  = min(cfg.calibRows, height(T));
X  = loadSignals(T, c.sig);
fB = X(:, c.idxF);
[~, ~, crossRes] = crossFreqResidual(T, fB, c, cfg);
[~, ~, vRes]     = crossVoltResidual(T, X, c, cfg);
[bF, bV] = biasStats(crossRes, vRes, c, cfg);
tF = thresholdFrom(bF(1:n), cfg, Inf);
tV = thresholdFrom(bV(1:n), cfg, Inf);
end

function [bF, bV] = biasStats(crossRes, vRes, c, cfg)
% [v12] (29) Sustained-bias statistic of the cross-PMU residuals:
%   'cusum'   : leaky two-sided CUSUM of the residual in noise units
%   'movmean' : causal moving average (v9-v11)
if strcmpi(cfgGet(cfg, 'biasMethod', 'movmean'), 'cusum')
    k   = cfgGet(cfg, 'cusumK', 0.5);
    rho = cfgGet(cfg, 'cusumLeak', 0.98);
    sF = NaN; sV = NaN;
    if isfield(c, 'crossResScale'), sF = c.crossResScale; end
    if isfield(c, 'vResScale'),     sV = c.vResScale;     end
    if ~(isfinite(sF) && sF > 0), sF = robustScaleFn(crossRes); end
    if ~(isfinite(sV) && sV > 0), sV = robustScaleFn(vRes);     end
    if ~(isfinite(sF) && sF > 0), sF = 1; end
    if ~(isfinite(sV) && sV > 0), sV = 1; end
    [bF, sdF] = leakyCusum(crossRes / sF, k, rho);
    [bV, sdV] = leakyCusum(vRes / sV,     k, rho);
    % [v13] (35) tail cut: keep the flag only while the recent residual
    %       still pushes the active CUSUM side by more than k
    gw = max(0, round(cfgGet(cfg, 'cusumGateWin', 0)));
    if gw > 0
        mF = movmean(crossRes / sF, [gw-1 0], 'omitnan');
        mV = movmean(vRes / sV,     [gw-1 0], 'omitnan');
        bF(~(sdF .* mF > k)) = 0;
        bV(~(sdV .* mV > k)) = 0;
    end
    bF(~isfinite(crossRes)) = NaN;
    bV(~isfinite(vRes))     = NaN;
else
    wB = max(1, round(cfgGet(cfg, 'biasWin', 30)));
    bF = movmean(crossRes, [wB-1 0], 'omitnan');
    bV = movmean(vRes,     [wB-1 0], 'omitnan');
end
end

function v = floorMax(v, f)
% [v6] Raise a threshold to its floor when both are finite.
if isfinite(v) && isfinite(f), v = max(v, f); end
end

function flag = replayDetect(Xr, scale, cfg)
% Replay search over all lags in [replayLagMin, replayLagMax]; the true
% lag is unknown.
% [v5] Compares FIRST DIFFERENCES, which do not depend on the slowly
%      moving operating point, so a replayed segment matches its source
%      exactly (up to replay noise) while two different quiet segments
%      do not. A row is searched only if the differences of at least
%      cfg.replayMinActCount signals show real activity, so quantised
%      or frozen segments cannot match each other.
% [v6] Causal output (see header, change 8).
N = size(Xr, 1);
flag = false(N, 1);
if isempty(Xr) || N < 2*cfg.replayM, return; end

M  = cfg.replayM;
nR = size(Xr, 2);
D  = [zeros(1, nR); diff(Xr)] ./ (sqrt(2) * scale(:)');   % ~unit noise for white noise
D(~isfinite(D)) = NaN;

actS = movstd(D, [M-1 0], 0, 1, 'omitnan') > cfg.replayMinAct;
act  = sum(actS, 2) >= min(cfgGet(cfg, 'replayMinActCount', 2), nR);
lagMax = min(cfg.replayLagMax, floor(N/2));

for lag = cfg.replayLagMin:lagMax
    d = max(abs(D(lag+1:N, :) - D(1:N-lag, :)), [], 2);
    match  = (d < cfg.replayTol) & act(lag+1:N) & act(1:N-lag);
    endWin = movsum(double(match), [M-1 0]) >= M;
    if any(endWin)
        % [v6] CAUSAL: alarm only from the row where M consecutive
        %      matching rows are complete (no back-filling).
        flag(find(endWin) + lag) = true;
    end
end
end

function [c, score] = globalBaseline(T, cal)
% Old Step-16 rule: global (non-causal) median/MAD, >= 2 signals, |z| > 3.5.
% [v10] score = second-largest |z| / 3.5 (continuous version, for AUC)
N = height(T); nS = numel(cal.sig);
F = false(N, nS);
Zabs = zeros(N, nS);
for j = 1:nS
    x = getCol(T, cal.sig{j});
    v = x(isfinite(x));
    if numel(v) < 10, continue; end
    med = median(v);
    md  = median(abs(v - med));
    if md > 0
        z = 0.6745 * (x - med) / md;
    else
        sd = std(v);
        if sd > 0, z = (x - med) / sd; else, continue; end
    end
    F(:,j) = abs(z) > 3.5;
    za = abs(z); za(~isfinite(za)) = 0;
    Zabs(:,j) = za;
end
c = sum(F, 2) >= 2;
zs = sort(Zabs, 2, 'descend');
if nS >= 2, score = zs(:,2) / 3.5; else, score = zs(:,1) / 3.5; end
end

function [chiC, intC, chiS, intS] = paperBaselines(det, cfg)
% [v10] Detectors of the related papers, applied to the SAME measurements.
%  (a) Chi-square residual test (Residual-Driven, Wu et al. 2023):
%      J = r'*S^-1*r on the causal residual vector r of the BESS signals;
%      S and the threshold come from the clean calibration rows; same
%      K-of-M persistence as the proposed method (fair FA comparison).
%  (b) Integral detector (Sun et al. 2025): J = sum over cfg.intWin rows
%      of the squared reconstructed attack; reconstruction = BESS-minus-
%      peer residual (frequency and voltage); threshold = sup of J over
%      clean calibration rows. Scores are returned as J / threshold.
N = size(det.Z, 1);
n = min(cfg.calibRows, N);
q = cfgGet(cfg, 'calibQuant', 99.9);

chiS = zeros(N,1); chiC = false(N,1);
R = det.Z;
if isfield(det, 'Zb'), R = det.Zb; end                         % [v12] ungated
R(~isfinite(R)) = 0;
use = std(R(1:n,:), 0, 1) > 0;
if any(use)
    Ru = R(:, use);
    S  = cov(Ru(1:n,:)) + 1e-6 * eye(nnz(use));
    J  = sum((Ru / S) .* Ru, 2);
    thr = prctileNoTbx(J(1:n), q);
    if isfinite(thr) && thr > 0
        chiS = J / thr;
        chiC = persistRule(chiS > 1, cfg.persistK, cfg.persistM);
    end
end

intS = zeros(N,1);
w = max(1, round(cfgGet(cfg, 'intWin', 60)));
chan = {det.crossRes, det.vRes};
if isfield(det, 'crossResB'), chan = {det.crossResB, det.vResB}; end   % [v12] ungated
for k = 1:numel(chan)
    e = chan{k};
    s = robustScaleFn(e(1:n));
    if ~(isfinite(s) && s > 0), continue; end
    Jk = movsum((e / s).^2, [w-1 0], 'omitnan');
    thr = max(Jk(1:n));                      % sup over attack-free rows
    if isfinite(thr) && thr > 0
        intS = max(intS, Jk / thr);
    end
end
intC = intS > 1;

chiC(det.insuff) = false;
intC(det.insuff) = false;
end

function s = proposedScore(det)
% [v10] Continuous evidence score of the proposed detector (for AUC):
% largest "residual / threshold" ratio over all checks (statistical
% layer: second-largest signal ratio, as the >= 2-signal rule), zero on
% rows classified as physical events or with insufficient data.
lam  = 1; if isfield(det, 'lam'),  lam  = det.lam;  end
dfac = 1; if isfield(det, 'dfac'), dfac = det.dfac; end
N = size(det.Z, 1);
cf = 1; if isfield(det, 'curFac'), cf = det.curFac; end          % [v11]
zthr = det.zThr * lam;
if cf ~= 1 && isfield(det, 'idxI') && ~isempty(det.idxI)
    zthr(:, det.idxI) = zthr(:, det.idxI) * cf;
end
zr = abs(det.Z) ./ zthr;  zr(~isfinite(zr)) = 0;
zs = sort(zr, 2, 'descend');
if size(zs,2) >= 2, s = zs(:,2); else, s = zs(:,1); end
cand = {abs(det.crossRes) ./ (det.crossThr .* lam .* dfac), ...
        abs(det.vRes)     ./ (det.crossVThr .* lam .* dfac), ...
        det.rocofAbs      ./ (det.rocofThr * lam), ...
        abs(det.vufRes)   ./ (det.vufThr * lam), ...
        det.iCM           ./ (det.iCMThr * lam * cf), ...
        2 * double(det.replayFlag)};
if isfield(det, 'biasF')
    cand{end+1} = abs(det.biasF) ./ (det.biasFThr .* lam .* dfac);
    cand{end+1} = abs(det.biasV) ./ (det.biasVThr .* lam .* dfac);
end
if isfield(det, 'angRes')                                          % [v12]
    cand{end+1} = abs(det.angRes) ./ (det.angThr * lam);
    cand{end+1} = abs(det.cufRes) ./ (det.cufThr * lam * cf);
end
if isfield(det, 'vCM')                                             % [v13]
    cand{end+1} = det.vCM ./ (det.vCMThr * lam);
end
for k = 1:numel(cand)
    x = cand{k} .* ones(N,1);
    x(~isfinite(x)) = 0;
    s = max(s, x);
end
s(det.physicalEvent | det.insuff) = 0;
end

function a = aucScore(y, s)
% [v10] Rank-based AUC (Mann-Whitney), ties averaged; no toolbox needed.
y = logical(y(:)); s = double(s(:)); s(~isfinite(s)) = 0;
nP = sum(y); nN = sum(~y);
if nP == 0 || nN == 0, a = NaN; return; end
[ss, ord] = sort(s);
[~, first, g] = unique(ss, 'first');
[~, last]     = unique(ss, 'last');
avgR = (first + last) / 2;
r = zeros(numel(s), 1);
r(ord) = avgR(g);
a = (sum(r(y)) - nP*(nP+1)/2) / (nP*nN);
end

function [Ta, GT] = makeAttacks(T, cal, cfg, seed)
% Randomized, labelled attack scenarios (evaluation only).
rng(seed, 'twister');
N  = height(T);
nS = numel(cal.sig);
X  = loadSignals(T, cal.sig);
X0 = X;

% [v8] Attack size unit: pooled global scale (v7) or per-file local noise
if strcmpi(cfgGet(cfg, 'attackScale', 'global'), 'local')
    aScale = cal.localScale;
else
    aScale = cal.globalScale;
end

lab = zeros(N,1); aid = zeros(N,1); mg = zeros(N,1);
tname = repmat("Normal", N, 1);

types  = ["FDIA_Bias", "Gradual_Bias", "Replay", "Burst", "Stealthy_FDIA"];
if cfgGet(cfg, 'useCoordinatedAttack', false)                      % [v12] (31)
    types(end+1) = "Coordinated_FDIA";
end
tSets  = {cal.idxF, cal.idxV, cal.idxI, 1:nS};
tNames = ["Frequency", "Voltage", "Current", "All"];

Lmax     = cfg.attackLenRange(2);
guard    = cfg.W;
startMin = max([cfg.W, cfg.replayLagMax, cfg.calibRows]) + 1;
availLen = N - startMin;
nAtt     = min(cfg.nAttacksPerRun, floor(availLen / (Lmax + guard)));

Ta = T;
GT.sample = table();
GT.events = table();
if nAtt < 1
    warning('File too short for attack generation (%d rows).', N);
    return;
end

slot = floor(availLen / nAtt);
typeOrder = mod((0:nAtt-1) + randi(numel(types)) - 1, numel(types)) + 1;
ev = cell(nAtt, 7);
pBiasF = zeros(N,1);  pBiasV = zeros(N,1);                        % [v12] (31)

for k = 1:nAtt
    L    = randi(cfg.attackLenRange);
    s0   = startMin + (k-1)*slot;
    room = max(1, slot - L - guard);
    s    = s0 + randi(room) - 1;
    rows = (s:s+L-1)';

    ty = types(typeOrder(k));
    ti = randi(numel(tSets));
    tgt = tSets{ti};
    tgtName = tNames(ti);
    m   = cfg.magLevels(randi(numel(cfg.magLevels)));
    sg  = 2*(rand > 0.5) - 1;
    lag = NaN;

    switch ty
        case "FDIA_Bias"
            for j = tgt
                X(rows,j) = X(rows,j) + sg*m*aScale(j);
            end
        case "Stealthy_FDIA"
            m = min(cfg.magLevels);
            for j = tgt
                X(rows,j) = X(rows,j) + sg*m*aScale(j);
            end
        case "Gradual_Bias"
            ramp = linspace(0, m, L)';
            for j = tgt
                X(rows,j) = X(rows,j) + sg*ramp*aScale(j);
            end
        case "Burst"
            P = randi([10 40]);
            b = sin(2*pi*(0:L-1)' / P);
            for j = tgt
                X(rows,j) = X(rows,j) + m*aScale(j)*b;
            end
        case "Coordinated_FDIA"                                     % [v12] (31)
            tgtName = "Coordinated";
            for j = [cal.idxF(:); cal.idxV(:)]'
                X(rows,j) = X(rows,j) + sg*m*aScale(j);
            end
            if ~isempty(cal.idxF), pBiasF(rows) = sg*m*aScale(cal.idxF); end
            if ~isempty(cal.idxV), pBiasV(rows) = sg*m*mean(aScale(cal.idxV)); end
        case "Replay"
            tgtName = "All"; m = 0;
            lag = randi([max(cfg.replayLagMin, 100), min(cfg.replayLagMax, s-1)]);
            X(rows,:) = X0(rows-lag, :) + ...
                cfg.replayNoiseLocal * randn(L, nS) .* cal.localScale;
    end

    lab(rows) = 1; aid(rows) = k; mg(rows) = m; tname(rows) = ty;
    ev(k,:) = {k, s, s+L-1, ty, tgtName, m, lag};
end

for j = 1:nS
    Ta.(cal.sig{j}) = X(:,j);
end

% [v12] (31) Coordinated attack: the same bias on cfg.coordNPeers peer PMUs
if any(pBiasF ~= 0) || any(pBiasV ~= 0)
    nCP = max(1, round(cfgGet(cfg, 'coordNPeers', 1)));
    for p = 1:min(nCP, numel(cal.peerFreq))
        Ta.(cal.peerFreq{p}) = getCol(T, cal.peerFreq{p}) + pBiasF;
    end
    vB0 = median(rowMean(X0(:, cal.idxV)), 'omitnan');
    for p = 1:min(nCP, numel(cal.peerVolt))
        xp = getCol(T, cal.peerVolt{p});
        ratio = median(xp, 'omitnan') / vB0;          % peer-to-BESS voltage units
        if ~isfinite(ratio), ratio = 1; end
        Ta.(cal.peerVolt{p}) = xp + pBiasV * ratio;
    end
end

% [v12] (27) Angle-aware attacker: BESS angles rotated consistently with
%       the injected frequency change, so the angle check is not a free win.
if cfgGet(cfg, 'attackAngleConsistent', false) && isfield(cal, 'angAllCols') && ...
        ~isempty(cal.angAllCols) && ~isempty(cal.idxF)
    dfA = X(:, cal.idxF) - X0(:, cal.idxF);
    dfA(~isfinite(dfA)) = 0;
    Ta = rotateAngles(Ta, cal.angAllCols, ...
        angSignOf(cal) * 2*pi*cal.Ts*cumsum(dfA), cal.angToRad);
end

GT.sample = table((1:N)', lab, aid, tname, mg, 'VariableNames', ...
    {'SampleRow','AttackLabel','AttackID','AttackType','Magnitude'});
GT.events = cell2table(ev, 'VariableNames', ...
    {'EventID','Start','End','Type','Target','Magnitude','Lag'});
GT.events.Type   = string(GT.events.Type);
GT.events.Target = string(GT.events.Target);
end

function [fSec, Vsec, Isec] = mitigate(det, cal)
% Causal, targeted trusted-value substitution during integrity concern.
% [v9] (20) Bounded-impact mitigation (each part switchable in cfg):
%   confirmed concern on a group -> peer estimate (else hold, as v8)
%   fast (raw) evidence on a group -> peer estimate, held mitHoldRows
%   otherwise -> measurement clamped to peer estimate +/- threshold
N = numel(det.fB);
F = det.flags;
V = rowMean(det.X(:, cal.idxV));
I = rowMax(det.X(:, cal.idxI));

bF = false(N,1); bV = false(N,1);                                  % [v9]
if isfield(F, 'biasF'), bF = F.biasF; bV = F.biasV; end
aF = false(N,1); cU = false(N,1);                                  % [v12]
if isfield(F, 'angFFlag'), aF = F.angFFlag; cU = F.cufFlag; end
evF = F.crossFlag | F.rocofFlag | F.replayFlag | bF | aF | any(F.statFlag(:, cal.idxF), 2);
vC = false(N,1); if isfield(F, 'vCMFlag'), vC = F.vCMFlag; end   % [v13]
evV = F.crossVFlag | F.vufFlag | F.replayFlag | bV | vC | any(F.statFlag(:, cal.idxV), 2);

fBad = det.concern & evF;
vBad = det.concern & evV;
iBad = det.concern & (F.crossVFlag | F.replayFlag | F.iCMFlag | cU | ...  % [v8] [v12]
                      any(F.statFlag(:, cal.idxI), 2));

% ---- [v9] options (defaults reproduce v8 when fields are missing) ----
o.clamp = isfield(det, 'mitClamp')    && det.mitClamp;
o.fast  = isfield(det, 'mitFast')     && det.mitFast;
o.whole = isfield(det, 'mitWholePMU') && det.mitWholePMU;
o.hold  = 0;   if isfield(det, 'mitHoldRows'), o.hold = det.mitHoldRows; end
lam     = 1;   if isfield(det, 'lam'),  lam = det.lam; end
dfac    = ones(N,1); if isfield(det, 'dfac'), dfac = det.dfac .* ones(N,1); end

fFast = false(N,1); vFast = false(N,1);
if o.fast
    fFast = evF & ~det.physicalEvent;
    vFast = evV & ~det.physicalEvent;
    if o.hold > 0
        fFast = movmax(double(fFast), [o.hold 0]) > 0;
        vFast = movmax(double(vFast), [o.hold 0]) > 0;
    end
end
if o.whole
    fFast = fFast | det.concern;
    vFast = vFast | det.concern;
end

fEst = det.fPeerS + det.crossOff;          % peer-based estimates
vEst = det.vPeerS + det.vOff;
gF = det.crossThr  .* lam .* dfac;         % clamp band = alarm threshold
gV = det.crossVThr .* lam .* dfac;
gF = gF .* ones(N,1); gV = gV .* ones(N,1);

fSec = det.fB; Vsec = V; Isec = I;
lastF = NaN; lastV = NaN; lastI = NaN;

for i = 1:N
    % ---------------- frequency ----------------
    okF = det.peerAvail(i) && ~det.peerDisturb(i) && isfinite(fEst(i));
    if fBad(i)
        if okF, fSec(i) = fEst(i); else, fSec(i) = lastF; end
    elseif fFast(i) && okF
        fSec(i) = fEst(i);
    else
        fs = det.fB(i);
        if o.clamp && isfinite(fs) && isfinite(fEst(i)) && isfinite(gF(i))
            fs = fEst(i) + min(max(fs - fEst(i), -gF(i)), gF(i));
        end
        fSec(i) = fs;
        if ~fFast(i) && isfinite(fs), lastF = fs; end
    end

    % ---------------- voltage ----------------
    okV = ~det.peerDisturb(i) && isfinite(vEst(i));
    if vBad(i)
        if okV, Vsec(i) = vEst(i); else, Vsec(i) = lastV; end
    elseif vFast(i) && okV
        Vsec(i) = vEst(i);
    else
        vs = V(i);
        if o.clamp && isfinite(vs) && isfinite(vEst(i)) && isfinite(gV(i))
            vs = vEst(i) + min(max(vs - vEst(i), -gV(i)), gV(i));
        end
        Vsec(i) = vs;
        if ~vFast(i) && isfinite(vs), lastV = vs; end
    end

    % ---------------- current (no peer estimate: v8 rule) ----------------
    if iBad(i)
        Isec(i) = lastI;
    elseif isfinite(I(i))
        lastI = I(i);
    end
end
end

function [P, S] = freqDecision(f, cal, cfg)
% BESS frequency-response dispatch (assumed droop with deadband).
dev = f - cal.fNom;
eff = sign(dev) .* max(abs(dev) - cfg.deadbandHz, 0);
P = -eff ./ (cfg.droopFullHz - cfg.deadbandHz);
P = min(max(P, -1), 1);
P(~isfinite(f)) = NaN;
S = sign(P);
end

function A = voltDecision(V, cal, cfg)
A = double(abs(V ./ cal.Vnom - 1) > cfg.voltLimitPU);
A(~isfinite(V)) = NaN;
end

function K = tripDecision(I, cal)
K = double(I > cal.Ilimit);
K(~isfinite(I)) = NaN;
end

function v = agree(a, b, mask)
if any(mask), v = mean(a(mask) == b(mask)); else, v = NaN; end
end

function r = rmseMask(a, b, mask)
k = mask & isfinite(a) & isfinite(b);
if any(k), r = sqrt(mean((a(k) - b(k)).^2)); else, r = NaN; end
end

function m = metricsFromCounts(TP, TN, FP, FN)
% [v5] All binary metrics from confusion counts (shared by per-scenario
% and pooled evaluation, so both use identical formulas).
m.TP = TP; m.TN = TN; m.FP = FP; m.FN = FN;
m.Precision   = TP / max(TP + FP, 1);
m.Recall      = TP / max(TP + FN, 1);
m.Specificity = TN / max(TN + FP, 1);
m.F1          = 2*m.Precision*m.Recall / max(m.Precision + m.Recall, eps);
m.FPR         = FP / max(FP + TN, 1);
m.FNR         = FN / max(FN + TP, 1);
m.Accuracy    = (TP + TN) / max(TP + TN + FP + FN, 1);
m.BalancedAccuracy = (m.Recall + m.Specificity) / 2;
den = sqrt(double(TP+FP) * double(TP+FN) * double(TN+FP) * double(TN+FN));
if den > 0, m.MCC = (double(TP)*double(TN) - double(FP)*double(FN)) / den; else, m.MCC = NaN; end
end

function m = binMetrics(y, p)
y = logical(y(:)); p = logical(p(:));
m = metricsFromCounts(sum(y & p), sum(~y & ~p), sum(~y & p), sum(y & ~p));
end

function [detd, delay] = eventDetection(E, pred, tolAfter)
% [v8] An event is detected only if an alarm STARTS (rising edge) between
% the attack start and attack end + tolAfter. An alarm that was already
% on before the attack began is a false alarm, not a detection.
n = height(E); N = numel(pred);
pred  = logical(pred(:));
onset = pred & ~[false; pred(1:end-1)];
detd = false(n,1); delay = nan(n,1);
for e = 1:n
    r = E.Start(e):min(N, E.End(e) + tolAfter);
    k = find(onset(r), 1);
    if ~isempty(k)
        detd(e) = true;
        delay(e) = k - 1;
    end
end
end

function n = countRuns(x, mergeRows)
% Number of alarm events. [v5] Runs separated by mergeRows rows or fewer
% are one alarm event (an operator sees one alarm, not a flicker).
% mergeRows = 0 (default) counts every run separately.
if nargin < 2, mergeRows = 0; end
x = logical(x(:));
d = diff([false; x; false]);
s = find(d == 1);
e = find(d == -1) - 1;
if isempty(s), n = 0; return; end
if mergeRows > 0 && numel(s) > 1
    gaps = s(2:end) - e(1:end-1) - 1;
    n = 1 + sum(gaps > mergeRows);
else
    n = numel(s);
end
end

function d = dilateAfter(y, k)
d = movmax(double(y(:)), [k 0]) > 0;
end

function S = summarizeBy(Tb, gvar, vars)
g = unique(string(Tb.(gvar)), 'stable');
S = table(g, 'VariableNames', {gvar});
gcol = string(Tb.(gvar));
for v = 1:numel(vars)
    mu = nan(numel(g),1); sd = nan(numel(g),1);
    for k = 1:numel(g)
        x = double(Tb.(vars{v})(gcol == g(k)));
        x = x(isfinite(x));
        if ~isempty(x)
            mu(k) = mean(x);
            sd(k) = std(x);
        end
    end
    S.([vars{v} '_mean']) = mu;
    S.([vars{v} '_std'])  = sd;
end
end

function [Tr, lostFrac] = commImpair(T, pLoss, burst, burstLen, dRows, seed)
% Emulated PMU -> decision-centre communication link (hold-last-value).
Tr = T;
N = height(T);
vn = T.Properties.VariableNames;
vn = vn(contains(vn, '.'));
pre = unique(extractBefore(string(vn), '.'));
rs = RandStream('mt19937ar', 'Seed', seed);
lostAll = 0; nStreams = 0;

for q = 1:numel(pre)
    cols = vn(startsWith(vn, pre(q) + "."));
    lost = false(N, 1);
    if pLoss > 0
        if ~burst
            lost = rand(rs, N, 1) < pLoss;
        else
            pBG = 1 / max(burstLen, 1);
            pGB = pLoss * pBG / max(1 - pLoss, eps);
            u = rand(rs, N, 1);
            bad = false;
            for i = 1:N
                if bad, bad = u(i) >= pBG; else, bad = u(i) < pGB; end
                lost(i) = bad;
            end
        end
        lost(1) = false;
    end

    idx = (1:N)'; idx(lost) = 0; idx = cummax(idx);
    if dRows > 0
        idx = idx(max(1, (1:N)' - dRows));
    end

    for j = 1:numel(cols)
        x = T.(cols{j});
        if isnumeric(x) || islogical(x)
            Tr.(cols{j}) = x(idx);
        end
    end
    lostAll = lostAll + sum(lost);
    nStreams = nStreams + 1;
end
lostFrac = lostAll / max(N * nStreams, 1);
end

function saveFig(fig, base)
% 300-dpi PNG + PDF for the paper (vector, image fallback for heavy figures)
drawnow;                                                  % [FIX]
try
    exportgraphics(fig, [base '.png'], 'Resolution', 300);
catch
    print(fig, [base '.png'], '-dpng', '-r300');
end
try
    exportgraphics(fig, [base '.pdf'], 'ContentType', 'vector');
catch
    try
        exportgraphics(fig, [base '.pdf'], 'ContentType', 'image', 'Resolution', 300);
    catch
        print(fig, [base '.pdf'], '-dpdf', '-bestfit');
    end
end
end

function safeSave(fig, path)
% [FIX] Robust PNG export: replaces saveas, which can hit a graphics
% handshake timeout on large figures. Falls back to print if needed.
drawnow;
try
    exportgraphics(fig, path, 'Resolution', 150);
catch
    print(fig, path, '-dpng', '-r150');
end
end

function x = toLogicalCol(v)
if islogical(v)
    x = v;
elseif isnumeric(v)
    x = v ~= 0 & isfinite(v);
else
    x = strcmpi(strtrim(string(v)), "true") | strtrim(string(v)) == "1";
end
x = x(:);
end

function addGroupErr(b, Y, SD)
hold on;
for k = 1:numel(b)
    try
        xk = b(k).XEndPoints;
    catch
        ng = size(Y,1); nb = size(Y,2); gw = min(0.8, nb/(nb+1.5));
        xk = (1:ng) - gw/2 + (2*k-1) * gw / (2*nb);
    end
    errorbar(xk, Y(:,k), zeros(size(SD(:,k))), SD(:,k), 'k.', 'LineWidth', 1);
end
hold off;
end

function shadeRuns(ax, tt, y)
% Shaded attack intervals (evaluation only). [v8] Kept out of legends.
y = y(:) ~= 0;
d = diff([false; y; false]);
s = find(d == 1); e = find(d == -1) - 1;
yl = ylim(ax);
hold(ax, 'on');
for k = 1:numel(s)
    p = patch(ax, [tt(s(k)) tt(e(k)) tt(e(k)) tt(s(k))], [yl(1) yl(1) yl(2) yl(2)], ...
        [1 0.85 0.85], 'EdgeColor', 'none', 'FaceAlpha', 0.6, ...
        'HandleVisibility', 'off');
    uistack(p, 'bottom');
end
hold(ax, 'off');
ylim(ax, yl);
end

%% ---------------------------------------------------------------------
%  STEP 33: THREE-LAYER CPS FEEDBACK FUNCTIONS
%% ---------------------------------------------------------------------

function [R, det0] = cpsRunMode(Tclean, Tatt, GT, calF, cal, cfg, c3, runMode, det0)
% One closed-loop run (one stream, one mode), plant <-> detector coupling
% solved by fixed-point iteration.
N      = height(Tatt);
lagRow = cpsReplayLag(GT, N);
B      = cpsBase(Tatt, Tclean, calF, cal, c3, cfg);              % [v5] cfg

if runMode == "NoDefense"
    R = cpsSimulate(B, [], lagRow, cal, cfg, c3, runMode);
    R.iterations = 1;  R.convergenceHz = 0;  R.converged = true;
    return;
end

dF = zeros(N, 1);
prevConcern = [];
R = [];
for it = 1:c3.maxIter
    if it == 1
        if isempty(det0), det0 = runDetector(Tatt, calF, cfg); end
        det = det0;
    else
        det = runDetector(cpsApplyDeltaF(Tatt, dF, calF, lagRow), calF, cfg);
    end
    S = cpsSimulate(B, det, lagRow, cal, cfg, c3, runMode);
    chg  = max(abs(S.dF - dF));
    same = ~isempty(prevConcern) && isequal(S.concern, prevConcern);
    dF = S.dF;
    prevConcern = S.concern;
    R = S;
    R.iterations = it;
    R.convergenceHz = chg;
    R.converged = it > 1 && same && chg < c3.tolHz;
    if R.converged, break; end
end
end

function B = cpsBase(Tatt, Tclean, calF, cal, c3, cfg)
% Open-loop quantities and DEVICE-layer self-diagnostics.
Xa = loadSignals(Tatt, calF.sig);
Xc = loadSignals(Tclean, calF.sig);
N  = size(Xa, 1);

B.fMeas0 = Xa(:, cal.idxF);
B.V      = rowMean(Xa(:, cal.idxV));
B.I      = rowMax(Xa(:, cal.idxI));
B.fGrid0 = Xc(:, cal.idxF);
if isempty(calF.peerFreq)
    B.fPeer0 = nan(N, 1);
else
    B.fPeer0 = median(peerMatrix(Tatt, calF.peerFreq, B.fMeas0, true, cfg), 2, 'omitnan'); % [v5]
    nSm = max(1, cfgGet(cfg, 'peerSmoothRows', 1));
    B.fPeer0 = movmean(B.fPeer0, [nSm-1 0], 'omitnan');                 % [v6] smoothed
end

chg   = [true; any(abs(diff(Xa)) > 0, 2)];
stale = movsum(double(chg), [c3.staleFrames-1 0]) == 0;
vpu   = B.V / cal.Vnom;
B.qualF = ~isfinite(B.fMeas0) | abs(B.fMeas0 - cal.fNom) > c3.fRangeHz | stale;
B.qualV = ~isfinite(B.V) | vpu < c3.vRangePU(1) | vpu > c3.vRangePU(2) | stale;
B.qualI = ~isfinite(B.I) | B.I < 0 | stale;
end

function lagRow = cpsReplayLag(GT, N)
% Replay lag of every row (physics consistency only; no layer reads it).
lagRow = zeros(N, 1);
if isempty(GT) || ~isstruct(GT) || ~isfield(GT, 'events') || isempty(GT.events)
    return;
end
E = GT.events;
for e = 1:height(E)
    if string(E.Type(e)) == "Replay" && isfinite(E.Lag(e))
        r = max(1, E.Start(e)):min(N, E.End(e));
        lagRow(r) = E.Lag(e);
    end
end
end

function Tm = cpsApplyDeltaF(T, dF, calF, lagRow)
% BESS power changes the frequency of the whole grid: BESS PMU and every
% online peer PMU measure the same dF.
N = height(T);
k = (1:N)';
src = k - lagRow;
src(src < 1) = k(src < 1);
Tm = T;
fName = calF.sig{calF.idxF};
Tm.(fName) = getCol(T, fName) + dF(src);
for p = 1:numel(calF.peerFreq)
    Tm.(calF.peerFreq{p}) = getCol(T, calF.peerFreq{p}) + dF;
end
% [v12] (33) The same frequency change rotates the BESS phasor angles
if isfield(calF, 'angCols') && ~isempty(calF.angCols)
    Tm = rotateAngles(Tm, calF.angAllCols, ...
        angSignOf(calF) * 2*pi*calF.Ts*cumsum(dF(src)), calF.angToRad);
end
end

function S = cpsSimulate(B, det, lagRow, cal, cfg, c3, runMode)
% Frame-by-frame closed loop (Device -> Edge -> Device -> Grid), with the
% Cloud -> Edge update every c3.cloudPeriodSec in Feedback mode.
% Note: the cloud adapts the statistical, cross-PMU, ROCOF and VUF
% thresholds; the common-mode current threshold stays at its
% commissioning value.
N      = numel(B.fMeas0);
Ts     = cal.Ts;
useDet = runMode ~= "NoDefense";
isFB   = runMode == "Feedback";

aP       = Ts / c3.plantTauSec;
Kp       = c3.plantGainHzPerPu;
dly      = max(0, round(c3.cmdDelaySec / Ts));
rampN    = c3.rampPuPerSec * Ts;
rampS    = c3.rampSafePuPerSec * Ts;
nEnter   = max(1, round(c3.quarEnterSec / Ts));
nRel     = max(1, round(c3.quarReleaseSec / Ts));
blk      = max(1, round(c3.cloudPeriodSec / Ts));
dCl      = max(0, round(c3.cloudLatencySec / Ts));
nGuard   = max(0, round(c3.cloudGuardSec / Ts));
nHist    = max(1, round(c3.cloudHistSec / Ts));
droopDen = cfg.droopFullHz - cfg.deadbandHz;

dF = zeros(N, 1);  fMeas = nan(N, 1);  fSec = nan(N, 1);
Vsec = nan(N, 1);  Isec = nan(N, 1);
Pcmd = nan(N, 1);  Pact = zeros(N, 1);
quar = false(N, 3);  safe = false(N, 1);
concern = false(N, 1);  riskRow = false(N, 1);  grp = false(N, 3);
cloudLog = zeros(0, 11);
qual = [B.qualF, B.qualV, B.qualI];

if useDet
    nS    = size(det.Z, 2);
    thr0  = [det.zThr(:)', det.crossThr, det.crossVThr, det.rocofThr, det.vufThr];
    Fsig  = [det.Z, det.crossRes, det.vRes, det.rocofAbs, det.vufRes];
    nFeat = size(Fsig, 2);
    FAC   = ones(N, nFeat);
    nCal  = min(cfg.calibRows, N);
    sc0   = nan(1, nFeat);
    for q = 1:nFeat, sc0(q) = robustScaleFn(Fsig(1:nCal, q)); end
    noiseF = ones(1, nFeat);
    budF   = ones(1, nFeat);
    trusted = false(N, 1);
    physAll = false(N, 1);
    pAvail = det.peerAvail;  pDist = det.peerDisturb;  cOff = det.crossOff;
    vPeer  = det.vPeerS;     vOff  = det.vOff;                % [v6] smoothed
else
    FAC = ones(N, 1);
end

lastF = NaN;  lastV = NaN;  lastI = NaN;
qState = false(1, 3);  cntBad = zeros(1, 3);  cntClean = zeros(1, 3);
PaPrev = 0;

for b0 = 1:blk:N
    b1 = min(N, b0 + blk - 1);

    if useDet && (isFB || b0 == 1)
        [cAll, gAll, flgAll, repAll, thrEff, physEvt] = cpsEdgeFuse(det, FAC, thr0, cal, cfg);
    end
    if useDet
        concern(b0:b1) = cAll(b0:b1);
        grp(b0:b1, :)  = gAll(b0:b1, :);
        physAll(b0:b1) = physEvt(b0:b1);
    end

    for k = b0:b1
        src = k - lagRow(k);
        if src < 1, src = k; end
        f  = B.fMeas0(k) + dF(src);
        fP = B.fPeer0(k) + dF(k);
        V  = B.V(k);
        I  = B.I(k);
        fMeas(k) = f;

        blind = false;
        if ~useDet
            fs = f;  vs = V;  is = I;
        else
            g = grp(k, :);
            bad = g;
            if isFB
                rel = nRel * (1 + (c3.riskReleaseMult - 1) * riskRow(k));
                for q = 1:3
                    if g(q)
                        cntBad(q) = cntBad(q) + 1;  cntClean(q) = 0;
                    else
                        cntClean(q) = cntClean(q) + 1;  cntBad(q) = 0;
                    end
                    if ~qState(q) && cntBad(q) >= nEnter, qState(q) = true;  end
                    if qState(q) && cntClean(q) >= rel,   qState(q) = false; end
                end
                quar(k, :) = qState;
                bad = g | qState | qual(k, :);
            end

            if bad(1)
                if pAvail(k) && ~pDist(k) && isfinite(cOff(k)) && isfinite(fP)
                    fs = fP + cOff(k);
                elseif g(1) || qual(k, 1)
                    fs = lastF;
                    blind = true;
                else
                    fs = f;
                end
            else
                fs = f;
                if isfinite(f), lastF = f; end
            end
            if bad(2)
                if isfinite(vPeer(k)) && ~pDist(k) && isfinite(vOff(k))
                    vs = vPeer(k) + vOff(k);
                elseif g(2) || qual(k, 2)
                    vs = lastV;
                else
                    vs = V;
                end
            else
                vs = V;
                if isfinite(V), lastV = V; end
            end
            if g(3) || (isFB && qual(k, 3))
                is = lastI;
            else
                is = I;
                if isfinite(I), lastI = I; end
            end
        end
        fSec(k) = fs;  Vsec(k) = vs;  Isec(k) = is;

        dev = fs - cal.fNom;
        eff = sign(dev) * max(abs(dev) - cfg.deadbandHz, 0);
        P = min(max(-eff / droopDen, -1), 1);
        if ~isfinite(fs), P = NaN; end
        Pcmd(k) = P;
        safe(k) = isFB && blind;

        kd = k - dly;
        if kd >= 1
            cmd = Pcmd(kd);  sm = safe(kd);
        else
            cmd = 0;  sm = false;
        end
        if ~isfinite(cmd), cmd = PaPrev; end
        if sm, r = rampS; else, r = rampN; end
        Pa = PaPrev + min(max(cmd - PaPrev, -r), r);
        Pact(k) = Pa;
        PaPrev = Pa;

        if k < N
            dF(k+1) = dF(k) + aP * (Kp * Pa - dF(k));
        end
    end

    if isFB && b1 < N
        rows = (b0:b1)';
        riskFrac = mean(concern(rows));
        high = riskFrac > c3.riskHighFrac;
        hr = [];
        nuis = zeros(1, nFeat);

        alarmLike = concern(1:b1) | any(quar(1:b1, :), 2);
        guard = movmax(double(alarmLike), [nGuard 0]) > 0;
        trusted(rows) = ~guard(rows) & ~any(qual(rows, :), 2) & ~physAll(rows);

        if ~high
            h0 = max(1, b1 - nHist + 1);
            hr = find(trusted(h0:b1)) + h0 - 1;
            if numel(hr) >= c3.cloudMinTrusted
                for q = 1:nFeat
                    sq = robustScaleFn(Fsig(hr, q));
                    if isfinite(sq) && isfinite(sc0(q)) && sc0(q) > 0
                        tgt = min(max(sq / sc0(q), c3.factorRange(1)), c3.factorRange(2));
                        tgt = min(max(tgt, noiseF(q) / c3.cloudMaxStep), noiseF(q) * c3.cloudMaxStep);
                        noiseF(q) = (1 - c3.cloudAlpha) * noiseF(q) + c3.cloudAlpha * tgt;
                    end
                end
            end
            if c3.useAlarmBudget
                ratio = abs(Fsig(rows, :)) ./ thrEff(rows, :);
                nuis = cpsMarginalAlarms(concern(rows), flgAll(rows, :), ...
                    repAll(rows), ratio, c3);
                rate = sum(nuis) / (numel(rows) * Ts / 3600);
                if rate > c3.faBudgetPerHour
                    up = nuis > 0;
                    budF(up) = min(budF(up) * c3.budgetStep, c3.budgetMax);
                elseif sum(nuis) == 0
                    budF = max(budF / c3.budgetDecay, 1);
                end
            end
        end

        newFac = min(max(noiseF .* budF, c3.factorRange(1)), c3.factorRange(2));
        a0 = min(N, b1 + 1 + dCl);
        FAC(a0:N, :) = repmat(newFac, N - a0 + 1, 1);
        riskRow(a0:N) = high;
        cloudLog(end+1, :) = [b1*Ts, a0*Ts, high, riskFrac, numel(hr), ...
            sum(nuis), mean(newFac(1:nS)), newFac(nS+1:nS+4)]; %#ok<AGROW>
    end
end

S.mode = runMode;
S.dF = dF;  S.fMeas = fMeas;  S.fSec = fSec;  S.Vsec = Vsec;  S.Isec = Isec;
S.Pcmd = Pcmd;  S.Pact = Pact;  S.fGrid = B.fGrid0 + dF;
S.concern = concern;  S.quar = quar;  S.safe = safe;  S.riskRow = riskRow;
S.qual = qual;  S.FAC = FAC;  S.cloudLog = cloudLog;
end

function [concern, grp, flg, rep, thrEff, physEvt] = cpsEdgeFuse(det, FAC, thr0, cal, cfg)
% Edge decision fusion with per-row threshold factors from the cloud.
% FAC = 1 reproduces the static Step-24 detector exactly.
nS = size(det.Z, 2);
d = det;
d.zThr      = thr0(1:nS) .* FAC(:, 1:nS);
d.crossThr  = thr0(nS+1) * FAC(:, nS+1);
d.crossVThr = thr0(nS+2) * FAC(:, nS+2);
d.rocofThr  = thr0(nS+3) * FAC(:, nS+3);
d.vufThr    = thr0(nS+4) * FAC(:, nS+4);
[concern, ~, ~, physEvt, F] = fuseFlags(d, cfg.minFlaggedStat, cfg.persistK, ...
    cfg.persistM, cfg.thrScale);
grp = [concern & (F.crossFlag | F.rocofFlag | F.replayFlag | F.biasF | F.angFFlag | ...
                  any(F.statFlag(:, cal.idxF), 2)), ...            % [v9] [v12]
       concern & (F.crossVFlag | F.vufFlag | F.replayFlag | F.biasV | F.vCMFlag | any(F.statFlag(:, cal.idxV), 2)), ... % [v9] [v13]
       concern & (F.crossVFlag | F.replayFlag | F.iCMFlag | F.cufFlag | ...
                  any(F.statFlag(:, cal.idxI), 2))];               % [v8] [v12]
flg = [F.statFlag, F.crossFlag, F.crossVFlag, F.rocofFlag, F.vufFlag];
rep = F.replayFlag;
% [v12] (33) effective thresholds: current factor and disturbance factor
N   = size(det.Z, 1);
zE  = d.zThr .* ones(N, nS);
cfE = cfgGet(cfg, 'curThrFactor', 1);
if ~isempty(cal.idxI), zE(:, cal.idxI) = zE(:, cal.idxI) * cfE; end
dfE = ones(N, 1);
if isfield(det, 'dfac'), dfE = det.dfac .* ones(N, 1); end
thrEff = [zE, d.crossThr .* dfE, d.crossVThr .* dfE, ...
          d.rocofThr .* ones(N,1), d.vufThr .* ones(N,1)] * cfg.thrScale;
end

function nuis = cpsMarginalAlarms(con, flg, rep, ratio, c3)
% An alarm run resting on ONE adaptable feature whose peak residual stays
% below c3.marginalRatio x its threshold is a probable nuisance alarm.
nuis = zeros(1, size(flg, 2));
d = diff([false; con(:); false]);
s = find(d == 1);
e = find(d == -1) - 1;
for r = 1:numel(s)
    rr = s(r):e(r);
    fired = any(flg(rr, :), 1);
    if nnz(fired) ~= 1 || any(rep(rr)), continue; end
    q = find(fired);
    pk = max(ratio(rr, q));
    if pk < c3.marginalRatio
        nuis(q) = nuis(q) + 1;
    end
end
end

function M = cpsMetrics(R, ref, y, ev, GT, cal, cfg)
% Evaluation only (ground truth is used here and nowhere else).
Ts = cal.Ts;
y  = logical(y(:));
mergeRows = cfgGet(cfg, 'faMergeRows', 0);                     % [v5]
M.F1 = NaN; M.Recall = NaN; M.Precision = NaN; M.EventDetectionRate = NaN;
M.MeanDelaySec = NaN; M.FalseAlarmsPerHour = NaN; M.AlarmRatePercent = NaN;

if R.mode ~= "NoDefense"
    pr = R.concern & ev;
    yDil = dilateAfter(y, cfg.eventTolAfter);
    normHours = sum(~y & ev) * Ts / 3600;
    M.FalseAlarmsPerHour = countRuns(pr & ~yDil, mergeRows) / max(normHours, eps);
    M.AlarmRatePercent = 100 * mean(pr(ev & ~y));
    if any(y)
        smC = scoreMask(y, ev, cfgGet(cfg, 'sampleTolAfter', 0));   % [v13] (34)
        mt = binMetrics(y(smC), pr(smC));
        [dtc, dly] = eventDetection(GT.events, pr, cfg.eventTolAfter);
        M.F1 = mt.F1;  M.Recall = mt.Recall;  M.Precision = mt.Precision;
        M.EventDetectionRate = mean(dtc);
        M.MeanDelaySec = mean(dly(dtc)) * Ts;
    end
end

Sc = sign(ref.Pcmd);  Sm = sign(R.Pcmd);
Ac = voltDecision(ref.Vsec, cal, cfg);  Am = voltDecision(R.Vsec, cal, cfg);
Kc = tripDecision(ref.Isec, cal);       Km = tripDecision(R.Isec, cal);
regs = {y & ev, ~y & ev};
dii = nan(1, 2);
for r = 1:2
    mF = regs{r} & isfinite(ref.Pcmd);
    mV = regs{r} & isfinite(ref.Vsec);
    mI = regs{r} & isfinite(ref.Isec);
    dii(r) = mean([agree(Sm, Sc, mF), agree(Am, Ac, mV), agree(Km, Kc, mI)], 'omitnan');
end
M.DII_Attack = dii(1);
M.DII_Normal = dii(2);
M.WrongFreqActions_Attack = NaN;
M.Pcmd_RMSE_Attack = NaN;
if any(y)
    mA = y & ev & isfinite(ref.Pcmd);
    M.WrongFreqActions_Attack = sum(Sm(mA) ~= Sc(mA));
    M.Pcmd_RMSE_Attack = rmseMask(R.Pcmd, ref.Pcmd, mA);
end

M.FreqDevRMSE_mHz = NaN;  M.FreqDevMax_mHz = NaN;
M.FreqRegulationLoss_mHz = NaN;  M.BESSEnergyError_puS = NaN;
if any(ev)
    dfe = R.fGrid(ev) - ref.fGrid(ev);
    M.FreqDevRMSE_mHz = 1000 * rmseMask(R.fGrid, ref.fGrid, ev);
    if any(isfinite(dfe)), M.FreqDevMax_mHz = 1000 * max(abs(dfe)); end
    M.FreqRegulationLoss_mHz = 1000 * (mean(abs(R.fGrid(ev) - cal.fNom), 'omitnan') - ...
        mean(abs(ref.fGrid(ev) - cal.fNom), 'omitnan'));
    M.BESSEnergyError_puS = sum(abs(R.Pact(ev) - ref.Pact(ev)), 'omitnan') * Ts;
end

anyQ = any(R.quar, 2);
M.DeviceQualityFlagPercent = 100 * mean(any(R.qual(ev, :), 2));
M.QuarantinePercent  = 100 * mean(anyQ(ev));
M.QuarantineEpisodes = countRuns(anyQ & ev);
M.SafeModePercent    = 100 * mean(R.safe(ev));
M.CloudUpdates       = size(R.cloudLog, 1);
M.ThresholdChangingUpdates = 0;
M.MeanThresholdFactor = 1;
if ~isempty(R.cloudLog)
    L = R.cloudLog(:, 7:11);
    Lp = [ones(1, size(L, 2)); L(1:end-1, :)];
    M.ThresholdChangingUpdates = sum(any(abs(L - Lp) > 0.01, 2));
    M.MeanThresholdFactor = mean(R.FAC(ev, :), 'all');
end
end

function v = cpsPick(S, key, var)
i = find(S.Key == key, 1);
if isempty(i), v = NaN; else, v = S.(var)(i); end
end


%% ---------------------------------------------------------------------
%  [v12] HELPER FUNCTIONS
%% ---------------------------------------------------------------------

function b = gatedMedian(x, W, gate)
% [v12] (30) Causal median of the current and previous W samples that
% ignores gated rows. gate = [] -> plain causal median (v11).
if nargin < 3 || isempty(gate)
    b = causalMedian(x, W);
    return;
end
x = x(:);
x(logical(gate(:))) = NaN;
b = movmedian(x, [W 0], 'omitnan');
end

function m = limitRuns(m, maxLen)
% [v12] (30) Cut every run of a logical mask after maxLen rows.
m = logical(m(:));
d = diff([false; m; false]);
s = find(d == 1);
e = find(d == -1) - 1;
for k = 1:numel(s)
    if e(k) - s(k) + 1 > maxLen
        m(s(k)+maxLen:e(k)) = false;
    end
end
end

function [g, sd] = leakyCusum(z, k, rho)
% [v12] (29) Leaky two-sided CUSUM: g+ = max(0, rho*g+ + z - k),
% g- = max(0, rho*g- - z - k), output max(g+, g-). The leak (rho < 1)
% bounds the memory to about 1/(1-rho) rows.
z = z(:);
z(~isfinite(z)) = 0;
N = numel(z);
g = zeros(N, 1);
sd = ones(N, 1);                       % [v13] +1 upper side active, -1 lower
gp = 0; gn = 0;
for i = 1:N
    gp = max(0, rho*gp + z(i) - k);
    gn = max(0, rho*gn - z(i) - k);
    g(i) = max(gp, gn);
    if gn > gp, sd(i) = -1; end
end
end

function tf = adaptMask(c, cfg)
% [v14] (38) Signals that use the adaptive noise scale.
tf = false(1, numel(c.sig));
if ~cfgGet(cfg, 'useAdaptiveScale', false), return; end
g = upper(char(cfgGet(cfg, 'adaptGroups', 'IV')));
if any(g == 'I'), tf(c.idxI) = true; end
if any(g == 'V'), tf(c.idxV) = true; end
end

function z = normRes(res, j, c, cfg, gate)
% [v14] (38) Residual of signal j in noise units: fixed commissioning
% scale, or the causal adaptive scale for the selected I/V channels.
if nargin < 5, gate = []; end
s0 = c.localScale(j);
am = adaptMask(c, cfg);
if am(j)
    z = res(:) ./ adaptiveScale(res, s0, cfg, gate);
else
    z = res(:) ./ s0;
end
end

function s = adaptiveScale(res, s0, cfg, gate)
% [v14] (38) Causal rolling robust scale (1.4826 x rolling MAD over the
% last cfg.adaptWin rows), floored at cfg.adaptMinFrac x s0. Gated rows
% (suspected attack, pass 2) are left out.
r = res(:);
N = numel(r);
if ~(isfinite(s0) && s0 > 0), s = s0 * ones(N,1); return; end
if nargin >= 4 && ~isempty(gate), r(logical(gate(:))) = NaN; end
w = max(10, round(cfgGet(cfg, 'adaptWin', 1200)));
m = movmedian(r, [w 0], 'omitnan');
s = 1.4826 * movmedian(abs(r - m), [w 0], 'omitnan');
s(~isfinite(s)) = s0;
s = max(s, cfgGet(cfg, 'adaptMinFrac', 0.5) * s0);
end

function m = scoreMask(y, ev, tol)
% [v13] (34) Rows scored at sample level: evaluation rows, minus the first
% tol rows after each attack end (tolerance zone, as in the event-level
% and false-alarm metrics). tol = 0 reproduces v12.
y = logical(y(:));
m = logical(ev(:));
if tol > 0
    m = m & ~(dilateAfter(y, tol) & ~y);
end
end

function [prec, rec] = opStatsPR(cTP, cFP, cFN, sel, d)
% [v13] (37) Pooled sample-level precision and recall of every grid
% setting over the selected files, for design d.
tp = squeeze(sum(cTP(sel,:,d), 1))';
fp = squeeze(sum(cFP(sel,:,d), 1))';
fn = squeeze(sum(cFN(sel,:,d), 1))';
prec = tp ./ max(tp + fp, 1);
rec  = tp ./ max(tp + fn, 1);
end

function [best, ok] = pickBalanced(rate, prec, rec, faH, maxFA)
% [v13] (37) Operating point that maximises min(EDR, Precision, Recall)
% among settings meeting maxFA (all settings if none meets it). Small
% tie-breaks: higher sum of the three, then fewer false alarms.
ok = faH <= maxFA;
if any(ok), cand = find(ok); else, cand = (1:numel(rate))'; end
A  = [rate(cand), prec(cand), rec(cand)];
sc = min(A, [], 2) + 1e-3 * sum(A, 2) - 1e-6 * faH(cand);
[~, b] = max(sc);
best = cand(b);
end

function k = angleUnitFactor(Tlist, cols)
% [v12] (26) 1 if the angle columns are in radians, pi/180 if in degrees.
mx = 0;
for c = 1:numel(Tlist)
    for q = 1:numel(cols)
        a = getCol(Tlist{c}, cols{q});
        a = a(isfinite(a));
        if ~isempty(a), mx = max(mx, max(abs(a))); end
    end
end
if mx > 2*pi + 0.5, k = pi/180; else, k = 1; end
end

function s = angSignOf(c)
% [v12] Sign convention of the PMU angle (+1: angle grows when f > fNom).
s = 1;
if isfield(c, 'angSign') && isfinite(c.angSign) && c.angSign ~= 0
    s = sign(c.angSign);
end
end

function fA = angleFreq(T, c, cfg)
% [v12] (26) Frequency derived from the BESS voltage phase angles:
%   f = fNom + sign * (wrapped angle increment) / (2*pi*Ts)
% Frozen (repeated) samples - e.g. hold-last-value after packet loss -
% are skipped and the next increment is divided by the number of rows
% since the last change, so lost frames do not create frequency spikes.
% Median over the three phases, then causal smoothing.
N  = height(T);
fA = nan(N, 1);
if ~isfield(c, 'angCols') || isempty(c.angCols), return; end
sg = angSignOf(c);
toRad = 1;
if isfield(c, 'angToRad') && isfinite(c.angToRad), toRad = c.angToRad; end
F = nan(N, numel(c.angCols));
for q = 1:numel(c.angCols)
    th = getCol(T, c.angCols{q}) * toRad;
    ok = find(isfinite(th));
    if numel(ok) < 2, continue; end
    keep = ok([true; diff(th(ok)) ~= 0]);     % rows where the angle changed
    if numel(keep) < 2, continue; end
    gap  = diff(keep);
    dth  = angle(exp(1i * diff(th(keep))));    % wrapped to (-pi, pi]
    d    = nan(N, 1);
    d(keep(2:end)) = dth ./ gap;
    F(:, q) = c.fNom + sg * d / (2*pi*c.Ts);
end
fA = median(F, 2, 'omitnan');
nSm = max(1, round(cfgGet(cfg, 'angSmoothRows', 6)));
fA = movmean(fA, [nSm-1 0], 'omitnan');
end

function r = angleResidual(fB, fA, cfg, gate)
% [v12] (26) Reported minus angle-derived frequency, around a causal
% offset (absorbs small constant convention differences).
if nargin < 4, gate = []; end
rc = fB(:) - fA(:);
r  = rc - gatedMedian(rc, cfg.W, gate);
end

function T = rotateAngles(T, cols, dthRad, toRad)
% [v12] (27)/(33) Add a rotation (radians) to phase-angle columns, wrapped
% back to the native range (+/-180 deg or +/-pi rad).
if ~(isfinite(toRad) && toRad > 0), return; end
lim = pi / toRad;
dthRad = dthRad(:);
for q = 1:numel(cols)
    if ~ismember(cols{q}, T.Properties.VariableNames), continue; end
    a = getCol(T, cols{q}) + dthRad / toRad;
    T.(cols{q}) = mod(a + lim, 2*lim) - lim;
end
end

function p = signRankP(d)
% [v12] (32) Two-sided Wilcoxon signed-rank p-value, no toolbox needed.
% Exact (all sign patterns) for n <= 15, normal approximation with tie
% and continuity correction otherwise. Zero differences are dropped.
d = d(:);
d = d(isfinite(d) & d ~= 0);
n = numel(d);
if n == 0, p = 1; return; end
[s, o] = sort(abs(d));
r = zeros(n, 1);
i = 1;
while i <= n
    j = i;
    while j < n && s(j+1) == s(i), j = j + 1; end
    r(o(i:j)) = (i + j) / 2;
    i = j + 1;
end
Wp = sum(r(d > 0));
mu = sum(r) / 2;
if n <= 15
    S = dec2bin(0:2^n-1, n) - '0';
    Wall = S * r;
    p = mean(abs(Wall - mu) >= abs(Wp - mu) - 1e-9);
else
    [~, ~, gI] = unique(abs(d));
    t = accumarray(gI, 1);
    sd = sqrt(n*(n+1)*(2*n+1)/24 - sum(t.^3 - t)/48);
    z = (abs(Wp - mu) - 0.5) / max(sd, eps);
    p = erfc(max(z, 0) / sqrt(2));
end
p = min(1, p);
end

function [lo, hi] = bootMeanCI(d, B)
% [v12] (32) Percentile bootstrap 95 % CI of the mean of d.
d = d(:);
n = numel(d);
if n < 2, lo = NaN; hi = NaN; return; end
mu = mean(d(randi(n, n, B)), 1);
lo = prctileNoTbx(mu, 2.5);
hi = prctileNoTbx(mu, 97.5);
end