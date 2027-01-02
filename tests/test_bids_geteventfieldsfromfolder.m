function test_bids_geteventfieldsfromfolder
    folder = tempname;
    root = fullfile(folder, 'mixed');
    mkdir(root);
    cleanup = onCleanup(@() rmdir(folder, 's'));
    assert(isempty(bids_geteventfieldsfromfolder(root)));

    eegDir = fullfile(root, 'sub-01', 'eeg');
    mkdir(eegDir);
    file = fullfile(eegDir, 'sub-01_task-x_events.tsv');
    cases = {{'type'}, {'trial_type'}, {'type' 'trial_type'}, {}, {'Type'}, {'TRIAL_TYPE'}};
    for i = 1:numel(cases)
        for withValue = [false true]
            fields = [cases{i} {'event_kind' 'event_type'}];
            expected = {'event_kind' 'event_type'};
            if ~isempty(cases{i})
                expected{end+1} = 'trial_type';
            end
            if withValue
                fields{end+1} = 'value';
                expected{end+1} = 'value';
            end
            writeText(file, ['onset\tduration\t' strjoin(fields, char(9)) '\n0\t0' repmat('\tx', 1, numel(fields)) '\n']);
            actual = bids_geteventfieldsfromfolder(root);
            assert(isequal(actual(:)', expected));
        end
    end

    sample = fullfile(fileparts(which('eeglab')), 'sample_data');
    EEG = pop_loadset('filename', 'eeglab_data.set', 'filepath', sample);
    writeText(fullfile(root, 'dataset_description.json'), '{"Name":"mixed","BIDSVersion":"1.9.0"}');
    writeText(fullfile(root, 'participants.tsv'), 'participant_id\nsub-01\nsub-02\n');
    headers = {'type', 'trial_type'};
    labels = {'S1' 'S2'; 'T1' 'T2'};
    for i = 1:2
        subject = sprintf('sub-%02d', i);
        eegDir = fullfile(root, subject, 'eeg');
        if ~exist(eegDir, 'dir'), mkdir(eegDir); end
        data = pop_select(EEG, 'channel', [3 4], 'point', (i-1)*256 + [1 256]);
        pop_saveset(data, 'filename', [subject '_task-x_eeg.set'], 'filepath', eegDir);
        writeText(fullfile(eegDir, [subject '_task-x_events.tsv']), ...
            ['onset\tduration\t' headers{i} '\n0\t0\t' labels{i,1} '\n1.5\t0\t' labels{i,2} '\n']);
    end
    assert(isequal(bids_geteventfieldsfromfolder(root), {'trial_type'}));
    [~, A] = pop_importbids(root, 'eventtype', 'trial_type', 'bidsevent', 'on', ...
        'bidschanloc', 'off', 'outputdir', fullfile(folder, 'out'));
    assert(numel(A) == 2);
    for i = 1:2
        assert(isequal({A(i).event.type}, labels(i, :)));
    end
    disp('test_bids_geteventfieldsfromfolder: folder scans and mixed import passed');
end

function writeText(file, contents)
    fid = fopen(file, 'wt');
    fprintf(fid, contents);
    fclose(fid);
end
