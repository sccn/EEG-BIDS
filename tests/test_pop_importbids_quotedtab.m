function test_pop_importbids_quotedtab
% Check quoted tabs in participant notes and in the shared TSV reader.
    folder = tempname;
    root = fullfile(folder, 'quotedtab');
    mkdir(root);
    cleanup = onCleanup(@() rmdir(folder, 's'));

    sample = fullfile(fileparts(which('eeglab')), 'sample_data');
    EEG = pop_loadset('filename', 'eeglab_data.set', 'filepath', sample);
    EEG = eeg_checkset(EEG);
    subjects = {'sub-03', 'sub-01', 'sub-02'};
    writeText(fullfile(root, 'dataset_description.json'), '{"Name":"test","BIDSVersion":"1.9.0"}');
    for i = 1:numel(subjects)
        eegDir = fullfile(root, subjects{i}, 'eeg');
        mkdir(eegDir);
        data = pop_select(EEG, 'channel', [3 4], 'point', (i-1)*128 + [1 128]);
        pop_saveset(data, 'filename', [subjects{i} '_task-test_eeg.set'], 'filepath', eegDir);
    end

    a = sprintf('"a\tx"');
    b = sprintf('"b\ty"');
    c = sprintf('"c\tz"');
    cases = {
        'first row',  {a, 'b', 'c'},   1:3;
        'second row', {'a', b, 'c'},   1:3;
        'every row',  {a, b, c},       1:3;
        'no tab',     {'"a"', 'b', 'c'}, 1:3;
        'open quote', {'"a', 'b', 'c'},  1:3;
        'subjects 1', {a, 'b', 'c'},   1;
    };
    failures = 0;
    for k = 1:size(cases, 1)
        try
            checkImport(root, fullfile(folder, sprintf('out%d', k)), subjects, cases{k, 2:3});
            fprintf('PASS %s\n', cases{k, 1});
        catch err
            failures = failures + 1;
            fprintf('FAIL %s: %s\n', cases{k, 1}, getReport(err));
        end
    end
    checkReader(folder);
    fprintf('PASS quoted tab reader cases\n');
    assert(failures == 0, '%d quoted tab import cases failed', failures);
end

function checkImport(root, out, subjects, notes, selected)
    participants = sprintf('participant_id\tnote\n');
    for i = 1:numel(subjects)
        participants = [participants sprintf('%s\t%s\n', subjects{i}, notes{i})];
    end
    writeText(fullfile(root, 'participants.tsv'), participants);

    options = {};
    if isscalar(selected)
        options = {'subjects', selected};
    end
    [S, A] = pop_importbids(root, 'bidsevent', 'off', 'outputdir', out, options{:});
    assert(isempty(S.etc.bidsimportinfo.faileddatasets), 'Unexpected failed file');
    assert(isequal({A.subject}, subjects(selected)), 'Unexpected ALLEEG subject order');
    assert(isequal({S.datasetinfo.subject}, subjects(selected)), 'Unexpected STUDY subject order');
    assert(isequal({S.datasetinfo.note}, notes(selected)), 'Participant notes changed');
end

function checkReader(folder)
    tab = char(9);
    description = ['"café' tab 'a ""quote""' tab 'x"'];
    file = fullfile(folder, 'test_channels.tsv');
    writeText(file, sprintf('name\tdescription\tsampling_frequency\r\n01\t%s\t500\r\n02\tplain\tn/a\r\n', description));
    before = dir(fullfile(tempdir, '*.tsv'));
    result = bids_loadfile(file);
    after = dir(fullfile(tempdir, '*.tsv'));
    assert(isempty(setdiff({after.name}, {before.name})), 'Temporary TSV left behind');
    expected = {'name', 'description', 'sampling_frequency'; ...
                '01', description, 500; ...
                '02', 'plain', NaN};
    assert(isequaln(result, expected), 'Wrong text or numeric values in CRLF channels.tsv');

    file = fullfile(folder, 'participants.tsv');
    writeText(file, sprintf('participant_id\tnote\tvalue\nsub-03\t"a\t1\nsub-01\tb"\t2\n'));
    expected = {'participant_id', 'note', 'value'; ...
                'sub-03', '"a', 1; ...
                'sub-01', 'b"', 2};
    assert(isequal(bids_loadfile(file), expected), 'An unpaired quote changed the table');
end

function writeText(file, contents)
    fid = fopen(file, 'w', 'n', 'UTF-8');
    fprintf(fid, '%s', contents);
    fclose(fid);
end
