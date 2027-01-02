function test_pop_importbids_digitids
% Check digit-only participant IDs in the reader and in saved imports.
  fprintf('Using %s\n', which('bids_loadfile'));
  sample = fullfile(fileparts(which('eeglab')), 'sample_data');
  EEG = pop_loadset('filename', 'eeglab_data.set', 'filepath', sample);
  EEG = eeg_checkset(EEG);
  source = {pop_select(EEG, 'channel', [3 4], 'point', [1 128]), ...
            pop_select(EEG, 'channel', [3 4], 'point', [129 256])};
  subjects = {'001', '002'};
  ages = {25, NaN};

  folder = tempname;
  root = fullfile(folder, 'digitids');
  mkdir(root);
  cleanup = onCleanup(@() rmdir(folder, 's'));
  writeBytes(fullfile(root, 'dataset_description.json'), '{"Name":"digitids","BIDSVersion":"1.9.0"}');
  for i = 1:numel(subjects)
    eegDir = fullfile(root, subjects{i}, 'eeg');
    mkdir(eegDir);
    pop_saveset(source{i}, 'filename', [subjects{i} '_task-rest_eeg.set'], 'filepath', eegDir);
  end

  participants = fullfile(root, 'participants.tsv');
  standard = sprintf('participant_id\tage\n001\t25\n002\tn/a\n');
  cases = {
    'plain', standard, 1, 1:2, {};
    'bom', [uint8([239 187 191]) uint8(standard)], 1, 1:2, {};
    'crlf', sprintf('age\tparticipant_id\r\n25\t001\r\nn/a\t002\r\n'), 2, 1:2, {};
    'indexed', standard, 1, 2, {'subjects', 2};
  };
  failures = 0;
  for k = 1:size(cases, 1)
    [name, contents, idColumn, indices, options] = cases{k, :};
    writeBytes(participants, contents);
    try
      out = fullfile(folder, name);
      [STUDY, ALLEEG] = pop_importbids(root, 'outputdir', out, options{:});
      assert(isequal({ALLEEG.subject}, subjects(indices)), 'Wrong dataset subjects');
      assert(isequal({STUDY.datasetinfo.subject}, subjects(indices)), 'Wrong study subjects');
      saved = load(fullfile(out, 'digitids.study'), '-mat', 'STUDY');
      assert(isequal({saved.STUDY.datasetinfo.subject}, subjects(indices)), 'Wrong saved study subjects');
      tbl = bids_loadfile(participants);
      assert(isequaln(tbl(2:end, 3-idColumn), ages'), 'Wrong participant ages');
      for i = 1:numel(indices)
        j = indices(i);
        eegDir = fullfile(out, subjects{j}, 'eeg');
        assert(endsWith(ALLEEG(i).filepath, fullfile(subjects{j}, 'eeg')), 'Wrong output folder');
        disk = pop_loadset('filename', ALLEEG(i).filename, 'filepath', eegDir);
        assert(isequal(ALLEEG(i).BIDS.pInfo{2, idColumn}, subjects{j}), 'Wrong participant ID');
        assert(isequal(disk.BIDS.pInfo{2, idColumn}, subjects{j}), 'Wrong saved participant ID');
        assert(isequal(disk.data, source{j}.data), 'Saved samples changed');
      end
      fprintf('PASS %s\n', name);
    catch err
      failures = failures + 1;
      fprintf('FAIL %s: %s\n', name, getReport(err, 'basic'));
    end
  end

  readerCases = {{'001'; 'sub-02'; '1e3'}, {'1'; '2'}};
  for k = 1:numel(readerCases)
    expected = readerCases{k};
    writeBytes(participants, ['participant_id' newline sprintf('%s\n', expected{:})]);
    try
      tbl = bids_loadfile(participants);
      assert(isequal(tbl(2:end, 1), expected), 'Participant IDs changed');
      fprintf('PASS reader %d\n', k);
    catch err
      failures = failures + 1;
      fprintf('FAIL reader %d: %s\n', k, getReport(err, 'basic'));
    end
  end
  assert(failures == 0, '%d participant ID cases failed', failures);
end

function writeBytes(file, contents)
  fid = fopen(file, 'wb');
  assert(fid >= 0, 'Could not write %s', file);
  count = fwrite(fid, contents, 'uint8');
  fclose(fid);
  assert(count == numel(contents), 'Incomplete write to %s', file);
end
