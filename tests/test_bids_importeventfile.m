function test_bids_importeventfile
    folder = tempname;
    mkdir(folder);
    cleanup = onCleanup(@() rmdir(folder, 's'));
    file = fullfile(folder, 'test_events.tsv');
    header = 'onset\tduration\ttrial_type\n';
    EEG = eeg_emptyset;
    EEG.nbchan = 1;
    EEG.srate = 100;
    EEG.pnts = 100;
    EEG.trials = 3;
    EEG.xmin = 0;
    EEG.xmax = 0.99;
    EEG.data = zeros(1, EEG.pnts, EEG.trials);

    % 1, last sample of the first and last trials
    checkImport(EEG, file, [header '0.99\t0\tX\n2.99\t0\tX\n'], [100 300], [1 3]);
    % 2, first and middle samples
    checkImport(EEG, file, [header '0\t0\tX\n1\t0\tX\n1.985\t0\tX\n'], [1 101 199.5], [1 2 2]);
    % 3, rounded onsets on either side of a trial boundary
    checkImport(EEG, file, [header '0.994\t0\tX\n0.996\t0\tX\n1.996\t0\tX\n'], ...
        [100.4 100.6 200.6], [1 2 3]);
    % 4, nearest sample after the recording
    checkImport(EEG, file, [header '2.99\t0\tX\n2.996\t0\tX\n3.5\t0\tX\n'], 300, 3);
    % 5, explicit epochs override the onset
    checkImport(EEG, file, ['onset\tduration\ttrial_type\tepoch\n' ...
        '0\t0\tX\t3\n1.5\t0\tX\t1\n'], [151 1], [1 3]);
    % 6, continuous recording
    EEG.trials = 1;
    EEG.data = EEG.data(:,:,1);
    checkImport(EEG, file, [header '0\t0\tX\n0.99\t0\tX\n'], [1 100], []);
    disp('test_bids_importeventfile: 6 cases passed');

    sample = fullfile(fileparts(which('eeglab')), 'sample_data');
    EEG = pop_loadset('filename', 'eeglab_data.set', 'filepath', sample);
    EEG = pop_select(EEG, 'channel', [3 4], 'time', [0 2]);
    EEG = pop_resample(EEG, 100);
    S = {'S1' 'S2'};
    T = {'T1' 'T2'};
    V = {'V1' 'V2'};
    % Headers, labels for type, trial_type, and default without value
    cases = {
        {'type'},              S,  S,  {};
        {'trial_type'},        {}, T,  {};
        {'type' 'trial_type'}, S,  T,  S;
        {},                    {}, {}, {};
        {'Type'},              S,  S,  {};
        {'TRIAL_TYPE'},        {}, T,  {};
    };
    for i = 1:size(cases, 1)
        for withValue = [false true]
            fields = cases{i, 1};
            expected = cases{i, 4};
            if withValue
                fields{end+1} = 'value';
                expected = V;
            end
            writeEvents(file, fields);
            checkLabels(EEG, file, cases{i, 2}, 'eventtype', 'type');
            checkLabels(EEG, file, cases{i, 3}, 'eventtype', 'trial_type');
            checkLabels(EEG, file, expected);
        end
    end
    disp('test_bids_importeventfile: 36 label cases passed');

    EEG = eeg_emptyset;
    EEG.srate = 100;
    EEG.data = zeros(1, 1000);
    EEG = eeg_checkset(EEG);
    % Header and two rows, latencies, one-based samples or text, extra Sample field
    cases = {
        {'Sample'; 'face'; 'house'}, [2.5 7.5], {}, {'face' 'house'};
        {'sample'; 'face'; 'house'}, [2.5 7.5], {'face' 'house'}, {};
        {'sample'; '3'; 'house'},    [2.5 7.5], {'3' 'house'}, {};
        {'sample' 'Sample'; '3' 'face'; '9' 'house'}, [4 10], {4 10}, {'face' 'house'};
        {'sample'; '3'; '9'},        [4 10],    {4 10}, {};
        {'Sample'; '3'; '9'},        [4 10],    {4 10}, {};
        {'sample'; '3'; 'n/a'},      [4 7.5],   {4 []}, {};
        {'sample'; '3'; ''},         [4 7.5],   {4 []}, {};
        {'sample'; '12'; 'NaN'},     [13 7.5],  {13 []}, {};
        {'sample'; ''; ''},          [2.5 7.5], {}, {};
        {'sample'; 'n/a'; 'n/a'},    [2.5 7.5], {}, {};
        {'SAMPLE'; '3.25'; '9.5'},   [4.25 10.5], {4.25 10.5}, {};
    };
    for i = 1:size(cases, 1)
        columns = cases{i, 1};
        rows = [{'onset' 'duration' 'trial_type'; '0.015' '0.015' 'D'; '0.065' '0' 'E'} ...
            columns {'label'; 'a'; 'b'}];
        writeRows(file, rows);
        [out, ~, raw] = bids_importeventfile(EEG, file, 'eventtype', 'trial_type');
        for field = {'event' 'urevent'}
            events = out.(field{1});
            [types, order] = sort({events.type});
            events = events(order);
            assert(isequal(types, {'D' 'E'}));
            assert(isequal([events.latency], cases{i, 2}));
            assert(isequal([events.duration], [1.5 0]));
            assert(isequal({events.label}, {'a' 'b'}));
            checkField(events, 'sample', cases{i, 3});
            checkField(events, 'Sample', cases{i, 4});
        end
        if i == 1
            assert(isequal(out.BIDS.eventInfo, {'onset' 'latency'; 'duration' 'duration'; ...
                'Sample' 'Sample'; 'label' 'label'; 'trial_type' 'type'}));
        elseif i == 8
            assert(isequal(raw(2:3, 4), {'3'; ''}));
        end
    end
    disp('test_bids_importeventfile: 12 sample cases passed');
end

function checkField(events, name, expected)
    if isempty(expected)
        assert(~isfield(events, name));
    else
        assert(isequal({events.(name)}, expected));
    end
end

function writeEvents(file, fields)
    rows = {'onset' 'duration'; '0' '0'; '1.5' '0'};
    for i = 1:numel(fields)
        switch lower(fields{i})
            case 'type'
                labels = {'S1'; 'S2'};
            case 'trial_type'
                labels = {'T1'; 'T2'};
            case 'value'
                labels = {'V1'; 'V2'};
        end
        rows(:, end+1) = [fields(i); labels];
    end
    writeRows(file, rows);
end

function writeRows(file, rows)
    fid = fopen(file, 'wt');
    for i = 1:3
        fprintf(fid, '%s\n', strjoin(rows(i, :), char(9)));
    end
    fclose(fid);
end

function checkLabels(EEG, file, expected, varargin)
    EEG = bids_importeventfile(EEG, file, varargin{:});
    assert(isequal([EEG.event.latency], [1 151]));
    if isempty(expected)
        assert(~isfield(EEG.event, 'type'));
    else
        assert(isequal({EEG.event.type}, expected));
        if ~isempty(varargin) && strcmp(varargin{2}, 'type') && ~contains(lower(fileread(file)), 'trial_type')
            assert(~isfield(EEG.event, 'trial_type'));
        end
    end
end

function checkImport(EEG, file, contents, latencies, epochs)
    fid = fopen(file, 'wt');
    fprintf(fid, contents);
    fclose(fid);
    EEG = bids_importeventfile(EEG, file, 'eventtype', 'trial_type');
    assert(numel(EEG.event) == numel(latencies));
    assert(all(abs([EEG.event.latency] - latencies) < 1e-9));
    if EEG.trials == 1
        assert(~isfield(EEG.event, 'epoch'));
    else
        assert(isequal([EEG.event.epoch], epochs));
    end
end
