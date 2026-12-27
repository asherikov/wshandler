TYPE?=repos
YAML_TOOL?=gojq
WSHANDLER?=./wshandler -y ${YAML_TOOL}

test: shellcheck
	@${MAKE} test_type TYPE=rosinstall
	@${MAKE} test_type TYPE=repos
	@${MAKE} wrap_test TEST=test_root_git
	@${MAKE} wrap_test TEST=test_clone_ws
	@${MAKE} wrap_test TEST=test_clone_ws_prefer_version
	@${MAKE} wrap_test TEST=test_unmanaged

test_clone_ws:
	rm -rf tests/clone
	${WSHANDLER} -r tests/clone -p shallow clone git https://github.com/asherikov/sharf.git main

test_clone_ws_prefer_version:
	rm -rf tests/clone_prefer
	# clone workspace root with --target-version overriding the branch
	${WSHANDLER} -r tests/clone_prefer -V 0.2.4 clone git https://github.com/asherikov/sharf.git main
	# workspace root should be at tag 0.2.4, not branch main
	test "$$(git -C tests/clone_prefer describe --tags --exact-match 2>/dev/null)" = "0.2.4"
	rm -rf tests/clone_prefer

test_type:
	@${MAKE} wrap_test TEST=test_update
	@${MAKE} wrap_test TEST=test_git_update_guards
	@${MAKE} wrap_test TEST=test_update_error
	@${MAKE} wrap_test TEST=test_remove
	@${MAKE} wrap_test TEST=test_scrape
	@${MAKE} wrap_test TEST=test_merge
	@${MAKE} wrap_test TEST=test_set_version
	@${MAKE} wrap_test TEST=test_pin
	@${MAKE} wrap_test TEST=test_branch
	@${MAKE} wrap_test TEST=test_init
	@${MAKE} wrap_test TEST=test_multilist
	@${MAKE} wrap_test TEST=test_tags
	@${MAKE} wrap_test TEST=test_sparse
	@${MAKE} wrap_test TEST=test_env_subst
	@${MAKE} wrap_test TEST=test_prefer_version
	@${MAKE} wrap_test TEST=test_prefer_version_root
	@${MAKE} wrap_test TEST=test_push_policy
	@${MAKE} wrap_test TEST=test_nowrap
	@${MAKE} wrap_test TEST=test_sed
	@${MAKE} wrap_test TEST=test_foreach
	@${MAKE} wrap_test TEST=test_version_number
	@${MAKE} wrap_test TEST=test_changelog
	@${MAKE} wrap_test TEST=test_release

wrap_test:
	@echo ""
	@echo "${TEST} >>> ##############################################################"
	${MAKE} --quiet ${TEST}
	@echo "${TEST} <<< ##############################################################"
	@echo ""

test_update:
	${WSHANDLER} -t ${TYPE} --root tests/update/ clean
	${WSHANDLER} -t ${TYPE} -r tests/update/ status
	${WSHANDLER} -t ${TYPE} -r tests/update/ -q status
	${WSHANDLER} -t ${TYPE} -r tests/update/ -u status
	${WSHANDLER} -t ${TYPE} -r tests/update/ --jobs 2 update "staticoma.*"
	test -d tests/update/staticoma
	test ! -d tests/update/catkin
	${WSHANDLER} -t ${TYPE} -r tests/update/ --jobs 2 update
	${WSHANDLER} -t ${TYPE} -r tests/update/ feature_branches "staticoma.*"
	${WSHANDLER} -t ${TYPE} -r tests/update/ feature_branches
	# test submodule
	test -f tests/update/qpmad_tag/doc/gh-pages/index.html
	test -f tests/update/qpmad_commit/doc/gh-pages/index.html
	${WSHANDLER} -t ${TYPE} --root tests/update/ status
	# policy: origin
	cd tests/update/staticoma && git remote set-url origin https://github.com/asherikov/nonexistent.git
	! ${WSHANDLER} -t ${TYPE} -r tests/update/ update staticoma
	${WSHANDLER} -t ${TYPE} -r tests/update/ --policy origin update staticoma
	# policy: unmodified
	test -d tests/update/staticoma
	touch tests/update/staticoma/x
	${WSHANDLER} -t ${TYPE} --policy unmodified -r tests/update/ --jobs 2 update | grep "Skipping modified"
	${WSHANDLER} -t ${TYPE} --root tests/update/ -j 2 clean staticoma
	test ! -d tests/update/staticoma
	test -d tests/update/catkin
	${WSHANDLER} -t ${TYPE} --root tests/update/ -j 2 clean
	# policy: shallow,nosubmodules
	${WSHANDLER} -t ${TYPE} -r tests/update/ --jobs 2 --policy shallow,nosubmodules update
	# test that submodule is missing
	test ! -f tests/update/qpmad_tag/doc/gh-pages/index.html
	test ! -f tests/update/qpmad_commit/doc/gh-pages/index.html
	${WSHANDLER} -t ${TYPE} -r tests/update/ is_source_space
	! ${WSHANDLER} -t ${TYPE} -r ./ is_source_space
	! ${WSHANDLER} -t ${TYPE} -r ./nonexistent is_source_space
	${WSHANDLER} -t ${TYPE} -r tests/update/ unshallow staticoma
	${WSHANDLER} -t ${TYPE} -r tests/update/ unshallow
	${WSHANDLER} -t ${TYPE} -r tests/update/ prune staticoma
	${WSHANDLER} -t ${TYPE} -r tests/update/ prune
	${WSHANDLER} -t ${TYPE} -r tests/update/ update staticoma
	${WSHANDLER} -t ${TYPE} --root tests/update/ status
	${WSHANDLER} -t ${TYPE} --root tests/update/ -l .${TYPE} status
	${WSHANDLER} -t ${TYPE} --list tests/update/.${TYPE} status
	test -d tests/update/staticoma_commit
	${WSHANDLER} -t ${TYPE} --root tests/update/ -j 2 clean "staticoma.*"
	test ! -d tests/update/staticoma
	test ! -d tests/update/staticoma_commit
	test -d tests/update/catkin
	${WSHANDLER} -t ${TYPE} --root tests/update/ -j 2 clean catkin/
	test ! -d tests/update/catkin
	${WSHANDLER} -t ${TYPE} --root tests/update/ -j 2 clean
	${WSHANDLER} -t ${TYPE} -r tests/update/ --jobs 2 --policy shallow,rebase,nolfs update
	${WSHANDLER} -t ${TYPE} --root tests/update/ status
	${WSHANDLER} -t ${TYPE} --root tests/update/ -j 2 clean
	${WSHANDLER} -t ${TYPE} -r tests/update/ --jobs 2 --policy rebase update
	${WSHANDLER} -t ${TYPE} --root tests/update/ status
	${WSHANDLER} -t ${TYPE} --root tests/update/ -j 2 clean
	! ${WSHANDLER} -t ${TYPE} --root tests/update_nonexistent/ -p shallow update
	mkdir -p tests/update_new_repo/repo
	cd tests/update_new_repo/repo/ && git init
	${WSHANDLER} -t ${TYPE} -r tests/update_new_repo --policy add scrape
	${WSHANDLER} -t ${TYPE} --root tests/update_new_repo -p shallow update

test_git_update_guards: setup_git
	rm -rf tests/git_update_guards
	mkdir -p tests/git_update_guards/ws
	cd tests/git_update_guards && git init --bare remote.git
	git -C tests/git_update_guards/remote.git symbolic-ref HEAD refs/heads/master
	cd tests/git_update_guards && git clone remote.git seed
	cd tests/git_update_guards/seed && printf 'A\n' > file && git add file && git commit -m base && git branch -M master && git tag target && git push origin master --tags
	cd tests/git_update_guards && git clone remote.git ws/child
	cd tests/git_update_guards && git clone remote.git root
	cd tests/git_update_guards/ws/child && printf 'B\n' > file && git add file && printf 'A\n' > file
	cd tests/git_update_guards/root && printf 'B\n' > file && git add file && printf 'A\n' > file
	cd tests/git_update_guards/seed && printf 'remote\n' > remote && git add remote && git commit -m remote && git push origin master
ifeq (${TYPE},rosinstall)
	printf -- '- git:\n    local-name: child\n    uri: %s\n    version: master\n' "$(CURDIR)/tests/git_update_guards/remote.git" > tests/git_update_guards/child.${TYPE}
	: > tests/git_update_guards/empty.${TYPE}
else
	printf 'repositories:\n    child:\n        type: git\n        url: %s\n        version: master\n' "$(CURDIR)/tests/git_update_guards/remote.git" > tests/git_update_guards/child.${TYPE}
	printf 'repositories: {}\n' > tests/git_update_guards/empty.${TYPE}
endif
	${WSHANDLER} -t ${TYPE} --root tests/git_update_guards/ws --list $(CURDIR)/tests/git_update_guards/child.${TYPE} update
	test "$$(git -C tests/git_update_guards/ws/child rev-parse HEAD)" = "$$(git -C tests/git_update_guards/seed rev-parse HEAD^)"
	test "$$(git -C tests/git_update_guards/ws/child show :file)" = "B"
	${WSHANDLER} -t ${TYPE} --root tests/git_update_guards/root --list $(CURDIR)/tests/git_update_guards/empty.${TYPE} update
	test "$$(git -C tests/git_update_guards/root rev-parse HEAD)" = "$$(git -C tests/git_update_guards/seed rev-parse HEAD^)"
	test "$$(git -C tests/git_update_guards/root show :file)" = "B"
	mkdir -p tests/git_update_guards/unborn
	cd tests/git_update_guards/unborn && git init && git remote add origin ../remote.git && git fetch
	${WSHANDLER} -t ${TYPE} --root tests/git_update_guards/unborn --list $(CURDIR)/tests/git_update_guards/empty.${TYPE} -V target update
	test "$$(git -C tests/git_update_guards/unborn describe --tags --exact-match 2>/dev/null)" = "target"
	rm -rf tests/git_update_guards

test_update_error:
	bash -c 'git() { return 99; }; export -f git; ${WSHANDLER} -t ${TYPE} -r tests/update/ update "__no_matching_repository__"'
	rm -rf tests/update_error
	mkdir -p tests/update_error
	${WSHANDLER} -t ${TYPE} -r tests/update_error add git repo nonexistent main
	! ${WSHANDLER} -t ${TYPE} -r tests/update_error update > tests/update_error/output 2>&1
	grep -F "WSH: Command update failed." tests/update_error/output
	! ${WSHANDLER} -t ${TYPE} -q -r tests/update_error update > tests/update_error/quiet_output 2>&1
	! grep -F "WSH: Command update failed." tests/update_error/quiet_output
	printf 'repositories: [\n' > tests/update_error/.${TYPE}
	mkdir -p tests/update_error/WSH: tests/update_error/failed.
	! ${WSHANDLER} -t ${TYPE} -r tests/update_error clean > tests/update_error/malformed_stdout 2> tests/update_error/malformed_stderr
	test ! -s tests/update_error/malformed_stdout
	grep -F "WSH: Command clean failed." tests/update_error/malformed_stderr
	test -d tests/update_error/WSH:
	test -d tests/update_error/failed.
	rm -rf tests/update_error

test_scrape:
	rm -rf tests/scrape
	mkdir -p tests/scrape
	cd tests/scrape; git clone --depth 1 https://github.com/asherikov/staticoma.git
	cd tests/scrape; git clone --depth 1 https://github.com/asherikov/qpmad.git
	${WSHANDLER} -t ${TYPE} -r tests/scrape --policy add scrape
	test -s tests/scrape/.${TYPE}
	${WSHANDLER} -t ${TYPE} -r tests/scrape status
	rm tests/scrape/.${TYPE}
	${WSHANDLER} -t ${TYPE} -r tests/scrape --policy add scrape tests/scrape
	test -s tests/scrape/.${TYPE}
	rm tests/scrape/.${TYPE}
	mkdir -p tests/scrape/test
	mv tests/scrape/qpmad tests/scrape/test
	${WSHANDLER} -t ${TYPE} -r tests/scrape --policy add scrape tests/scrape/test
	test -s tests/scrape/.${TYPE}
	${WSHANDLER} -t ${TYPE} -r tests/scrape status
	rm tests/scrape/.${TYPE}
	${WSHANDLER} -t ${TYPE} -r tests/scrape --policy clean scrape
	test ! -s tests/scrape/.${TYPE}
	test ! -d tests/scrape/staticoma
	test ! -d tests/scrape/test/qpmad

test_merge:
	rm -rf tests/merge
	mkdir -p tests/merge
	touch tests/merge/.${TYPE}
	${WSHANDLER} -t ${TYPE} -r tests/merge merge tests/merge_a/.${TYPE}
	${WSHANDLER} -t ${TYPE} -r tests/merge status | grep staticoma1.git > /dev/null
	${WSHANDLER} -t ${TYPE} -r tests/merge merge tests/merge_b/.${TYPE}
	${WSHANDLER} -t ${TYPE} -r tests/merge status | grep staticoma1.git > /dev/null
	${WSHANDLER} -t ${TYPE} -r tests/merge -p replace merge tests/merge_b/.${TYPE}
	${WSHANDLER} -t ${TYPE} -r tests/merge status | grep staticoma.git > /dev/null

test_remove:
	rm -Rf tests/remove
	cp -r tests/update tests/remove
	${WSHANDLER} -t ${TYPE} --root tests/remove/ remove staticoma_commit
	${WSHANDLER} -t ${TYPE} --root tests/remove/ remove_by_url "https://github.com/ros-gbp/catkin-release.git"

test_init:
	rm -rf tests/init_${TYPE} tests/init_${TYPE}_nolfs
	${WSHANDLER} -t ${TYPE} --root tests/init_${TYPE} -p shallow init git https://github.com/asherikov/staticoma.git
	${WSHANDLER} -t ${TYPE} --root tests/init_${TYPE}_nolfs -p shallow,nolfs init git https://github.com/asherikov/staticoma.git
	rm -rf tests/init_${TYPE}/ && mkdir tests/init_${TYPE}/
	touch tests/init_${TYPE}/.${TYPE}
	cd tests/init_${TYPE}/ && git clone --depth 1 https://github.com/asherikov/staticoma.git
	${WSHANDLER} -t ${TYPE} -r tests/init_${TYPE} -p add scrape
	! grep "init_${TYPE}" tests/init_${TYPE}/.${TYPE}

test_set_version:
	${WSHANDLER} -t ${TYPE} --root tests/update/ set_version_by_url https://github.com/asherikov/qpmad.git master
	! ${WSHANDLER} -t ${TYPE} --root tests/update/ set_version_by_url NONE NONE
	${WSHANDLER} -t ${TYPE} --root tests/update/ set_version_by_name qpmad_tag 1.3.0
	grep 1.3.0 tests/update/.${TYPE} > /dev/null

test_pin:
	cp tests/pin/.${TYPE} tests/pin/.${TYPE}.test_pin
	${WSHANDLER} -t ${TYPE} --root tests/pin/ -p shallow update
	# versions start as commit hashes
	grep '6a6b5d7' tests/pin/.${TYPE} > /dev/null
	grep '4c7e4e2' tests/pin/.${TYPE} > /dev/null
	# pin replaces hashes with tags when tags are available
	${WSHANDLER} -t ${TYPE} --root tests/pin/ pin
	# qpmad: tag 1.3.0 points at this commit, so hash is replaced by tag
	grep '1\.3\.0' tests/pin/.${TYPE} > /dev/null
	! grep '6a6b5d7' tests/pin/.${TYPE} > /dev/null
	# staticoma: no tag at this commit, so hash is kept
	grep '4c7e4e2' tests/pin/.${TYPE} > /dev/null
	${WSHANDLER} -t ${TYPE} --root tests/pin/ clean
	mv tests/pin/.${TYPE}.test_pin tests/pin/.${TYPE}

test_branch:
	cp tests/update/.${TYPE} tests/update/.${TYPE}.test_branch
	${WSHANDLER} -t ${TYPE} --root tests/update/ clean
	${WSHANDLER} -t ${TYPE} --root tests/update/ -p shallow update
	${WSHANDLER} -t ${TYPE} --root tests/update/ branch show
	rm -Rf tests/update/staticoma_master/README.md
	${WSHANDLER} -t ${TYPE} --root tests/update/ branch new as_remove_readme
	env GIT_AUTHOR_NAME="Your Name" GIT_AUTHOR_EMAIL="you@example.com" GIT_COMMITTER_NAME="Your Name" GIT_COMMITTER_EMAIL="you@example.com" ${WSHANDLER} -t ${TYPE} --root tests/update/ commit "Remove README.md"
	${WSHANDLER} -t ${TYPE} --root tests/update/ set_version_to_branch as_remove_readme
	! ${WSHANDLER} -t ${TYPE} --root tests/update/ set_version_to_branch as_nonexistent
	${WSHANDLER} -t ${TYPE} --root tests/update/ status
	grep as_remove_readme tests/update/.${TYPE} > /dev/null
	! grep as_nonexistent tests/update/.${TYPE} > /dev/null
	${WSHANDLER} -t ${TYPE} --root tests/update/ branch merge as_remove_readme master
	${WSHANDLER} -t ${TYPE} --root tests/update/ set_version_by_name staticoma_master master
	${WSHANDLER} -t ${TYPE} --root tests/update/ branch allnew as_new
	${WSHANDLER} -t ${TYPE} --root tests/update/ set_version_to_branch as_new
	${WSHANDLER} -t ${TYPE} --root tests/update/ status
	grep as_new tests/update/.${TYPE} > /dev/null
	${WSHANDLER} -t ${TYPE} --root tests/update/ set_version_to_hash
	${WSHANDLER} -t ${TYPE} --root tests/update/ status
	! grep as_new tests/update/.${TYPE} > /dev/null
	mv tests/update/.${TYPE}.test_branch tests/update/.${TYPE}

test_multilist:
	${WSHANDLER} -t ${TYPE} --list tests/update/.${TYPE} --list tests/remove/.${TYPE} --root tests/update/ status
	${WSHANDLER} -t ${TYPE} --list tests/update/.${TYPE} --list tests/remove/.${TYPE} status
	! ${WSHANDLER} -t ${TYPE} --list tests/update/.${TYPE} --list-discover status
	${WSHANDLER} -t ${TYPE} --root tests/update/ --list-discover status
	cp tests/remove/.${TYPE} tests/update/multilist.${TYPE}
	${WSHANDLER} -t ${TYPE} --root tests/update/ --list-discover status
	rm tests/update/multilist.${TYPE}
	mv tests/update/.${TYPE} tests/update/renamed.${TYPE}
	${WSHANDLER} -t ${TYPE} --root tests/update/ status
	mv tests/update/renamed.${TYPE} tests/update/.${TYPE}
	${WSHANDLER} -t ${TYPE} --list tests/update/.${TYPE} --list tests/remove/.${TYPE} status
	${WSHANDLER} -t ${TYPE} --list tests/update/.${TYPE} --list tests/remove/.${TYPE} --root tests/update/ -p shallow update

test_tags:
	${WSHANDLER} -t ${TYPE} --root tests/tags/ -T tag1 status | grep catkin
	! ${WSHANDLER} -t ${TYPE} --root tests/tags/ -T tag1 status | grep qpmad
	! ${WSHANDLER} -t ${TYPE} --root tests/tags/ -T tag status | grep qpmad
	${WSHANDLER} -t ${TYPE} --root tests/tags/ -T tag2 status | grep staticoma
	! ${WSHANDLER} -t ${TYPE} --root tests/tags/ -T tag2 status | grep qpmad
	${WSHANDLER} -t ${TYPE} --root tests/tags/ -T tag3 status | grep staticoma
	${WSHANDLER} -t ${TYPE} --root tests/tags/ -T tag3 status | grep qpmad
	! ${WSHANDLER} -t ${TYPE} --root tests/tags/ -T tag3 status | grep catkin
	${WSHANDLER} -t ${TYPE} --root tests/tags/ -T tag1 -T tag2 status | grep catkin
	${WSHANDLER} -t ${TYPE} --root tests/tags/ -T tag1 -T tag2 status | grep staticoma
	! ${WSHANDLER} -t ${TYPE} --root tests/tags/ -T tag1 -T tag2 status | grep qpmad

test_sparse:
	${WSHANDLER} -t ${TYPE} --root tests/sparse/ clean
	${WSHANDLER} -t ${TYPE} --root tests/sparse -p shallow,nolfs,nosubmodules update
	${WSHANDLER} -t ${TYPE} --root tests/sparse -p shallow,nolfs,nosubmodules update
	test -f tests/sparse/catkin/.git/info/sparse-checkout
	test -d tests/sparse/catkin/cmake
	test ! -e tests/sparse/catkin/doc

test_root_git:
	rm -Rf tests/root_git
	mkdir -p tests/root_git
	touch tests/root_git/.repos
	touch tests/root_git/.rosinstall
	cd tests/root_git; git init
	${WSHANDLER} --root tests/root_git -p shallow,nosubmodules update

test_unmanaged:
	rm -rf tests/unmanaged/
	mkdir -p tests/unmanaged/
	cd tests/unmanaged/ && git clone --depth 1 https://github.com/asherikov/staticoma.git
	${WSHANDLER} --unmanaged prune tests/unmanaged/staticoma
	${WSHANDLER} -U unshallow tests/unmanaged/staticoma
	${WSHANDLER} -U update tests/unmanaged/staticoma
	${WSHANDLER} -U feature_branches tests/unmanaged/staticoma
	${WSHANDLER} -U clean tests/unmanaged/staticoma
	test ! -d tests/unmanaged/staticoma

test_env_subst:
	WSH_TEST_GIT_HOST=https://github.com ${WSHANDLER} -t ${TYPE} --root tests/env_subst/ -e status | grep "https://github.com/asherikov/staticoma.git"
	! WSH_TEST_GIT_HOST=https://github.com ${WSHANDLER} -t ${TYPE} --root tests/env_subst/ status 2>&1 | grep "https://github.com/asherikov/staticoma.git"

test_prefer_version:
	${WSHANDLER} -t ${TYPE} --root tests/prefer_version/ clean
	# prefer a nonexistent ref: at least one repo must check it out, should fail
	! ${WSHANDLER} -t ${TYPE} -r tests/prefer_version/ -V nonexistent_branch_that_does_not_exist update
	# prefer an existing tag (1.3.0 exists in qpmad, 1.2.0 exists in staticoma)
	${WSHANDLER} -t ${TYPE} -r tests/prefer_version/ -V 1.3.0 update
	${WSHANDLER} -t ${TYPE} --root tests/prefer_version/ status | grep 1.3.0
	touch tests/prefer_version/qpmad/local_change
	! ${WSHANDLER} -t ${TYPE} -r tests/prefer_version/ --policy unmodified -V master update qpmad
	rm tests/prefer_version/qpmad/local_change
	# prefer an existing branch (master exists in both repos)
	${WSHANDLER} -t ${TYPE} --root tests/prefer_version/ clean
	${WSHANDLER} -t ${TYPE} -r tests/prefer_version/ -V master update
	${WSHANDLER} -t ${TYPE} --root tests/prefer_version/ status | grep master
	# clean up
	${WSHANDLER} -t ${TYPE} --root tests/prefer_version/ clean

test_prefer_version_root: setup_git
	rm -Rf tests/prefer_version_root
	mkdir -p tests/prefer_version_root
	# init workspace root as a git repo with a remote; commit the repolist
	# so checkout does not conflict with untracked files
	cd tests/prefer_version_root && git init && git remote add origin https://github.com/asherikov/sharf.git
	cd tests/prefer_version_root && git fetch && git checkout main
	cd tests/prefer_version_root && echo "repositories:" > .${TYPE} && git add -f .${TYPE} && git commit -m "init"
	# update with --target-version should checkout tag 0.2.4 for workspace root
	${WSHANDLER} -t ${TYPE} --root tests/prefer_version_root/ -V 0.2.4 update
	test "$$(git -C tests/prefer_version_root describe --tags --exact-match 2>/dev/null)" = "0.2.4"
	rm -Rf tests/prefer_version_root

test_push_policy:
	# setup: create local bare repo to use as remote (avoids network prompts)
	rm -rf tests/push_policy
	mkdir -p tests/push_policy/bare_qpmad
	cd tests/push_policy/bare_qpmad && git init --bare
	# clone real repo, then point origin to local bare repo
	cd tests/push_policy && git clone --depth 1 https://github.com/asherikov/qpmad.git qpmad
	BARE_QPMAD=$$(cd tests/push_policy/bare_qpmad && pwd); \
	git -C tests/push_policy/qpmad remote set-url origin "$$BARE_QPMAD"
	# generate repository list using wshandler scrape, then pin to set version to hash/tag
	${WSHANDLER} -t ${TYPE} -r tests/push_policy --policy add scrape
	${WSHANDLER} -t ${TYPE} -r tests/push_policy pin
	# version policy: repos matching the list version should be skipped (no push attempted)
	${WSHANDLER} -t ${TYPE} --root tests/push_policy/ -p version push 2>&1 | grep "Skipping"
	# default policy: should attempt push to local bare repo (should succeed, no "Skipping")
	! ${WSHANDLER} -t ${TYPE} --root tests/push_policy/ -p default push 2>&1 | grep "Skipping"

test_nowrap:
	# default status: must include the repository URL column in the output table
	${WSHANDLER} -t ${TYPE} --root tests/update/ status | grep "github.com/asherikov/staticoma.git"
	${WSHANDLER} -t ${TYPE} --root tests/update/ status | grep "github.com/asherikov/qpmad.git"
	# status policy is dropped: -p default and unknown policies no longer affect status
	${WSHANDLER} -t ${TYPE} --root tests/update/ -p default status | grep "github.com/asherikov/staticoma.git"
	${WSHANDLER} -t ${TYPE} --root tests/update/ -p nonexistent_policy status | grep "github.com/asherikov/staticoma.git"
	# header must still be present
	${WSHANDLER} -t ${TYPE} --root tests/update/ -w status | grep "name"
	${WSHANDLER} -t ${TYPE} --root tests/update/ -w status | grep "actual version"
	# -w/--nowrap preserves all fields (URL column is still present even when cropped)
	${WSHANDLER} -t ${TYPE} --root tests/update/ -w status | grep "github.com/asherikov/staticoma.git"
	${WSHANDLER} -t ${TYPE} --root tests/update/ -w status | grep "github.com/asherikov/qpmad.git"
	# without -w/--nowrap: natural column widths are used and may exceed the terminal width
	COLUMNS=40 ${WSHANDLER} -t ${TYPE} --root tests/update/ -q status | awk 'length > 40 { found=1 } END { exit !found }'
	# -w/--nowrap combined with -q still includes URL when terminal is wide enough
	${WSHANDLER} -t ${TYPE} --root tests/update/ -q -w status | grep "github.com/asherikov/staticoma.git"

test_sed:
	# sed replaces github.com with example.com in repo URLs
	${WSHANDLER} -t ${TYPE} --root tests/update/ -s 's|github\.com|example.com|g' status | grep "example.com/asherikov/staticoma.git"
	${WSHANDLER} -t ${TYPE} --root tests/update/ -s 's|github\.com|example.com|g' status | grep "example.com/asherikov/qpmad.git"
	# multiple sed commands: replace github.com with example.com and asherikov with user
	${WSHANDLER} -t ${TYPE} --root tests/update/ -s 's|github\.com|example.com|g' -s 's|asherikov|user|g' status | grep "example.com/user/staticoma.git"
	${WSHANDLER} -t ${TYPE} --root tests/update/ -s 's|github\.com|example.com|g' -s 's|asherikov|user|g' status | grep "example.com/user/qpmad.git"
	# without sed, URLs should remain unchanged
	${WSHANDLER} -t ${TYPE} --root tests/update/ status | grep "github.com/asherikov/staticoma.git"
	! ${WSHANDLER} -t ${TYPE} --root tests/update/ status | grep "example.com"
	# sed with update: the replaced URL should be passed to the clone command
	rm -rf tests/update/staticoma tests/update/qpmad
	! ${WSHANDLER} -t ${TYPE} --root tests/update/ -s 's|github\.com|invalid\.invalid|g' update 2>&1
	${WSHANDLER} -t ${TYPE} --root tests/update/ status | grep "github.com/asherikov/staticoma.git"

test_foreach:
	rm -rf tests/foreach
	${WSHANDLER} -t ${TYPE} -r tests/foreach -p shallow init git https://github.com/asherikov/staticoma.git https://github.com/asherikov/qpmad.git
	# foreach without package names: runs on all repos
	${WSHANDLER} -t ${TYPE} -r tests/foreach foreach git 'pwd' 2>&1 | grep -v 'WSH:' | grep -c 'tests/foreach' | grep '^2$$'
	# foreach with a single package name: runs only on that package
	${WSHANDLER} -t ${TYPE} -r tests/foreach foreach git staticoma 'pwd' 2>&1 | grep -v 'WSH:' | grep -c 'staticoma' | grep '^1$$'
	# foreach with a glob pattern: matches multiple repos
	${WSHANDLER} -t ${TYPE} -r tests/foreach foreach git 'staticoma.*' 'pwd' 2>&1 | grep -v 'WSH:' | grep -c 'tests/foreach' | grep '^1$$'
	# foreach with multiple package names
	${WSHANDLER} -t ${TYPE} -r tests/foreach foreach git staticoma qpmad 'pwd' 2>&1 | grep -v 'WSH:' | grep -c 'tests/foreach' | grep '^2$$'
	# foreach with nonexistent package: should produce no output
	test -z "$$(${WSHANDLER} -t ${TYPE} -r tests/foreach foreach git nonexistent 'pwd' 2>&1 | grep -v 'WSH:')"
	${WSHANDLER} -t ${TYPE} -r tests/foreach clean

# Workspace initialization for version_number tests: clears repo list and
# adds a repository.
# Parameters:
#   VN_DIR - repo subdirectory under tests/version_number/
test_version_number_init:
	rm -f tests/version_number/.${TYPE}
	${WSHANDLER} -t ${TYPE} -r tests/version_number add git ${VN_DIR} dummy main

# Workspace initialization for release tests: creates two version-bearing
# repos with an initial commit and a feature commit each.
test_release_init:
	rm -rf tests/release
	mkdir -p tests/release/repo_a tests/release/repo_b
	cp tests/version_number_data/all/CMakeLists.txt tests/release/repo_a/
	cp tests/version_number_data/all/CMakeLists.txt tests/release/repo_b/
	cp tests/release_data/.${TYPE} tests/release/.${TYPE}
	${WSHANDLER} -t ${TYPE} -r tests/release foreach git \
		'git init -q && git add -A && git commit -q -m "init" && echo "1" > x && git add x && git commit -q -m "feat"'

test_version_number: setup_git
	# --- setup: copy pregenerated fixtures ---
	rm -rf tests/version_number
	cp -a tests/version_number_data tests/version_number
	# Create single-file test directories from all/ fixtures (reuse, not duplicate)
	mkdir -p tests/version_number/cmake_only tests/version_number/pkg_xml
	mkdir -p tests/version_number/pyproj tests/version_number/vcpkg
	mkdir -p tests/version_number/missing tests/version_number/tagging
	mkdir -p tests/version_number/unmanaged tests/version_number/empty
	cp tests/version_number/all/CMakeLists.txt tests/version_number/cmake_only/
	cp tests/version_number/all/package.xml tests/version_number/pkg_xml/
	cp tests/version_number/all/pyproject.toml tests/version_number/pyproj/
	cp tests/version_number/all/vcpkg.json tests/version_number/vcpkg/
	cp tests/version_number/all/CMakeLists.txt tests/version_number/missing/
	cp tests/version_number/all/CMakeLists.txt tests/version_number/tagging/
	cp tests/version_number/all/CMakeLists.txt tests/version_number/unmanaged/
	# Create projects/ and multipkg/ fixtures from all/ (reuse, not duplicate)
	mkdir -p tests/version_number/projects/proj_a tests/version_number/projects/proj_b
	mkdir -p tests/version_number/multipkg/pkg_a tests/version_number/multipkg/pkg_b
	sed 's/foo/a/' tests/version_number/all/CMakeLists.txt > tests/version_number/projects/proj_a/CMakeLists.txt
	sed 's/foo/b/;s/1.0.0/2.0.0/' tests/version_number/all/CMakeLists.txt > tests/version_number/projects/proj_b/CMakeLists.txt
	sed 's/foo/a/' tests/version_number/all/CMakeLists.txt > tests/version_number/multipkg/pkg_a/CMakeLists.txt
	sed 's/foo/b/' tests/version_number/all/CMakeLists.txt > tests/version_number/multipkg/pkg_b/CMakeLists.txt

	# --- test: CMakeLists.txt only, bump_patch ---
	${MAKE} test_version_number_init VN_DIR=cmake_only
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p bump_patch version_number
	grep 'project(foo VERSION 1.0.1)' tests/version_number/cmake_only/CMakeLists.txt > /dev/null

	# --- test: CMakeLists.txt only, bump_minor ---
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p bump_minor version_number
	grep 'project(foo VERSION 1.1.0)' tests/version_number/cmake_only/CMakeLists.txt > /dev/null

	# --- test: CMakeLists.txt only, bump_major ---
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p bump_major version_number
	grep 'project(foo VERSION 2.0.0)' tests/version_number/cmake_only/CMakeLists.txt > /dev/null

	# --- test: set ---
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p set version_number 0.9.9
	grep 'project(foo VERSION 0.9.9)' tests/version_number/cmake_only/CMakeLists.txt > /dev/null

	# --- test: package.xml only ---
	${MAKE} test_version_number_init VN_DIR=pkg_xml
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p bump_patch version_number
	grep '<version>1.0.1</version>' tests/version_number/pkg_xml/package.xml > /dev/null

	# --- test: pyproject.toml only ---
	${MAKE} test_version_number_init VN_DIR=pyproj
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p bump_patch version_number
	grep 'version = "1.0.1"' tests/version_number/pyproj/pyproject.toml > /dev/null

	# --- test: vcpkg.json only ---
	${MAKE} test_version_number_init VN_DIR=vcpkg
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p bump_patch version_number
	grep '"version": "1.0.1"' tests/version_number/vcpkg/vcpkg.json > /dev/null

	# --- test: all four files, consistent versions ---
	${MAKE} test_version_number_init VN_DIR=all
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p bump_patch version_number
	grep 'project(foo VERSION 1.0.1)' tests/version_number/all/CMakeLists.txt > /dev/null
	grep '<version>1.0.1</version>' tests/version_number/all/package.xml > /dev/null
	grep 'version = "1.0.1"' tests/version_number/all/pyproject.toml > /dev/null
	grep '"version": "1.0.1"' tests/version_number/all/vcpkg.json > /dev/null

	# --- test: inconsistent versions, bump should fail ---
	${MAKE} test_version_number_init VN_DIR=inconsistent
	! ${WSHANDLER} -t ${TYPE} -r tests/version_number -p bump_patch version_number

	# --- test: inconsistent versions, set should succeed ---
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p set version_number 3.0.0
	grep 'project(foo VERSION 3.0.0)' tests/version_number/inconsistent/CMakeLists.txt > /dev/null
	grep '<version>3.0.0</version>' tests/version_number/inconsistent/package.xml > /dev/null

	# --- test: missing files are skipped with warning ---
	${MAKE} test_version_number_init VN_DIR=missing
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p bump_patch version_number
	grep 'project(foo VERSION 1.0.1)' tests/version_number/missing/CMakeLists.txt > /dev/null
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p bump_patch version_number
	grep 'project(foo VERSION 1.0.2)' tests/version_number/missing/CMakeLists.txt > /dev/null

	# --- test: no files and no git repo, should fail ---
	${MAKE} test_version_number_init VN_DIR=empty
	! ${WSHANDLER} -t ${TYPE} -r tests/version_number -p bump_patch version_number empty

	# --- test: default policy is 'set', requires version ---
	${MAKE} test_version_number_init VN_DIR=missing
	! ${WSHANDLER} -t ${TYPE} -r tests/version_number version_number
	${WSHANDLER} -t ${TYPE} -r tests/version_number version_number 7.7.7
	grep 'project(foo VERSION 7.7.7)' tests/version_number/missing/CMakeLists.txt > /dev/null

	# --- test: set without version should fail ---
	! ${WSHANDLER} -t ${TYPE} -r tests/version_number -p set version_number

	# --- test: invalid version format should fail ---
	! ${WSHANDLER} -t ${TYPE} -r tests/version_number -p set version_number 1.2.x

	# --- test: relaxed version formats are accepted and normalized ---
	${MAKE} test_version_number_init VN_DIR=missing
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p set version_number 1.2 missing
	grep 'project(foo VERSION 1.2.0)' tests/version_number/missing/CMakeLists.txt > /dev/null
	${MAKE} test_version_number_init VN_DIR=missing
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p set version_number v1 missing
	grep 'project(foo VERSION 1.0.0)' tests/version_number/missing/CMakeLists.txt > /dev/null
	${MAKE} test_version_number_init VN_DIR=missing
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p set version_number V2.3 missing
	grep 'project(foo VERSION 2.3.0)' tests/version_number/missing/CMakeLists.txt > /dev/null

	# --- test: tag policy (commit + git tag) ---
	cd tests/version_number/tagging && git init -q && git add -A
	cd tests/version_number/tagging && git -c user.name=test -c user.email=test@test commit -m "init" -q
	${MAKE} test_version_number_init VN_DIR=tagging
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p bump_patch,tag version_number
	grep 'project(foo VERSION 1.0.1)' tests/version_number/tagging/CMakeLists.txt > /dev/null
	git -C tests/version_number/tagging tag --list | grep '1.0.1' > /dev/null
	git -C tests/version_number/tagging log --oneline | grep 'Bump version to 1.0.1' > /dev/null

	# --- test: tag with set policy, same version (should skip commit/tag) ---
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p set,tag version_number 1.0.1 tagging 2>&1 | grep "Skipping tag"
	! git -C tests/version_number/tagging tag --list | grep '1.0.2' > /dev/null
	git -C tests/version_number/tagging log --oneline | grep -q 'Bump version to 1.0.1'

	# --- test: tag with set policy, new version (should commit/tag) ---
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p set,tag version_number 1.0.2 tagging
	grep 'project(foo VERSION 1.0.2)' tests/version_number/tagging/CMakeLists.txt > /dev/null
	git -C tests/version_number/tagging tag --list | grep '1.0.2' > /dev/null
	git -C tests/version_number/tagging log --oneline | grep 'Bump version to 1.0.2' > /dev/null

	# --- test: repo filtering ---
	rm -f tests/version_number/.${TYPE}
	${WSHANDLER} -t ${TYPE} -r tests/version_number add git projects/proj_a dummy main
	${WSHANDLER} -t ${TYPE} -r tests/version_number add git projects/proj_b dummy main
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p bump_patch version_number projects/proj_a
	grep 'project(a VERSION 1.0.1)' tests/version_number/projects/proj_a/CMakeLists.txt > /dev/null
	grep 'project(b VERSION 2.0.0)' tests/version_number/projects/proj_b/CMakeLists.txt > /dev/null
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p bump_patch version_number projects/proj_b
	grep 'project(a VERSION 1.0.1)' tests/version_number/projects/proj_a/CMakeLists.txt > /dev/null
	grep 'project(b VERSION 2.0.1)' tests/version_number/projects/proj_b/CMakeLists.txt > /dev/null
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p set version_number 5.0.0 projects/proj_a projects/proj_b
	grep 'project(a VERSION 5.0.0)' tests/version_number/projects/proj_a/CMakeLists.txt > /dev/null
	grep 'project(b VERSION 5.0.0)' tests/version_number/projects/proj_b/CMakeLists.txt > /dev/null

	# --- test: nonexistent repo ---
	! ${WSHANDLER} -t ${TYPE} -r tests/version_number -p bump_patch version_number nonexistent

	# --- test: multi-package repo (version files in subdirectories, not root) ---
	${MAKE} test_version_number_init VN_DIR=multipkg
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p bump_patch version_number
	grep 'project(a VERSION 1.0.1)' tests/version_number/multipkg/pkg_a/CMakeLists.txt > /dev/null
	grep 'project(b VERSION 1.0.1)' tests/version_number/multipkg/pkg_b/CMakeLists.txt > /dev/null

	# --- test: multi-package repo, inconsistent versions, bump should fail ---
	echo 'project(b VERSION 2.0.0)' > tests/version_number/multipkg/pkg_b/CMakeLists.txt
	! ${WSHANDLER} -t ${TYPE} -r tests/version_number -p bump_patch version_number

	# --- test: multi-package repo, inconsistent versions, set should succeed ---
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p set version_number 3.0.0
	grep 'project(a VERSION 3.0.0)' tests/version_number/multipkg/pkg_a/CMakeLists.txt > /dev/null
	grep 'project(b VERSION 3.0.0)' tests/version_number/multipkg/pkg_b/CMakeLists.txt > /dev/null

	# --- test: root version files take priority over subdirectory ones ---
	${MAKE} test_version_number_init VN_DIR=root_priority
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p bump_patch version_number
	grep 'project(root VERSION 1.0.1)' tests/version_number/root_priority/CMakeLists.txt > /dev/null
	grep 'project(sub VERSION 2.0.0)' tests/version_number/root_priority/sub_pkg/CMakeLists.txt > /dev/null

	# --- test: arbitrary-depth package discovery with subdir exclusion ---
	${MAKE} test_version_number_init VN_DIR=deep
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p bump_patch version_number
	grep 'project(pkg_a VERSION 1.0.1)' tests/version_number/deep/pkg_a/CMakeLists.txt > /dev/null
	grep 'project(pkg_b VERSION 1.0.1)' tests/version_number/deep/nested/pkg_b/CMakeLists.txt > /dev/null
	grep 'project(sub VERSION 2.0.0)' tests/version_number/deep/nested/pkg_b/sub/CMakeLists.txt > /dev/null

	# --- test: --unmanaged flag (process directory without repo list) ---
	${WSHANDLER} -U -p bump_patch version_number tests/version_number/unmanaged
	grep 'project(foo VERSION 1.0.1)' tests/version_number/unmanaged/CMakeLists.txt > /dev/null
	${WSHANDLER} --unmanaged -p set version_number 9.8.7 tests/version_number/unmanaged
	grep 'project(foo VERSION 9.8.7)' tests/version_number/unmanaged/CMakeLists.txt > /dev/null

	# --- test: --unmanaged with nonexistent directory should fail ---
	! ${WSHANDLER} -U -p bump_patch version_number tests/version_number/nonexistent_dir

	# --- test: --unmanaged without any directory should fail ---
	! ${WSHANDLER} -U -p bump_patch version_number

	# --- test: multi-line project() in CMakeLists.txt ---
	${MAKE} test_version_number_init VN_DIR=mline
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p bump_patch version_number mline
	grep '  VERSION 1.0.1)' tests/version_number/mline/CMakeLists.txt > /dev/null
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p set version_number 5.0.0 mline
	grep '  VERSION 5.0.0)' tests/version_number/mline/CMakeLists.txt > /dev/null

	# --- test: tag-based version discovery requires file and tag to match ---
	mkdir -p tests/version_number/tag_discover
	printf 'cmake_minimum_required(VERSION 3.8)\nproject(foo VERSION 1.2.3)\n' > tests/version_number/tag_discover/CMakeLists.txt
	cd tests/version_number/tag_discover && git init -q && git add -A
	cd tests/version_number/tag_discover && git -c user.name=test -c user.email=test@test commit -q -m "init"
	# Tag older than file version: mismatch must fail.
	cd tests/version_number/tag_discover && git tag 0.5.0
	${MAKE} test_version_number_init VN_DIR=tag_discover
	! ${WSHANDLER} -t ${TYPE} -r tests/version_number -p bump_patch version_number tag_discover
	# Tag newer than file version: mismatch must fail.
	cd tests/version_number/tag_discover && git tag 2.0.0
	! ${WSHANDLER} -t ${TYPE} -r tests/version_number -p bump_patch version_number tag_discover
	# Non-semver tags are ignored, but the largest semver tag still has to
	# match the file version, so this still fails.
	cd tests/version_number/tag_discover && git tag release-2024-01
	cd tests/version_number/tag_discover && git tag v9.9.9-rc1
	! ${WSHANDLER} -t ${TYPE} -r tests/version_number -p bump_patch version_number tag_discover

	# --- test: version discovery matches complete tag names only ---
	mkdir -p tests/version_number/tag_names
	printf 'cmake_minimum_required(VERSION 3.8)\nproject(foo VERSION 1.2.3)\n' > tests/version_number/tag_names/CMakeLists.txt
	cd tests/version_number/tag_names && git init -q && git add -A \
		&& git -c user.name=test -c user.email=test@test commit -q -m "init"
	cd tests/version_number/tag_names && git tag v9.9.9-rc1
	cd tests/version_number/tag_names && git tag 1.2.3-rc1
	cd tests/version_number/tag_names && git tag backup-99.0.0
	${MAKE} test_version_number_init VN_DIR=tag_names
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p bump_patch,tag version_number tag_names
	grep 'project(foo VERSION 1.2.4)' tests/version_number/tag_names/CMakeLists.txt > /dev/null
	git -C tests/version_number/tag_names tag --list | grep -qx '1.2.4'

	# --- test: tag-only repositories ignore prefixed and prerelease tags by default ---
	mkdir -p tests/version_number/tag_only_invalid
	cd tests/version_number/tag_only_invalid && git init -q
	cd tests/version_number/tag_only_invalid && printf 'base\n' > file && git add file \
		&& git -c user.name=test -c user.email=test@test commit -q -m "init" \
		&& git tag v9.9.9-rc1 && git tag 1.2.3-rc1 && git tag backup-99.0.0
	${MAKE} test_version_number_init VN_DIR=tag_only_invalid
	! ${WSHANDLER} -t ${TYPE} -r tests/version_number -p bump_patch,tag version_number tag_only_invalid
	! git -C tests/version_number/tag_only_invalid tag --list | grep -Eq '^(9\.9\.10|1\.2\.4|99\.0\.1)$$'

	# --- test: configurable version prefix applies to discovery and creation ---
	mkdir -p tests/version_number/tag_prefix
	printf 'cmake_minimum_required(VERSION 3.8)\nproject(foo VERSION 1.2.3)\n' > tests/version_number/tag_prefix/CMakeLists.txt
	cd tests/version_number/tag_prefix && git init -q && git add -A \
		&& git -c user.name=test -c user.email=test@test commit -q -m "init"
	cd tests/version_number/tag_prefix && git tag release-1.2.3
	cd tests/version_number/tag_prefix && git tag 8.0.0
	cd tests/version_number/tag_prefix && git tag v9.9.9-rc1
	${MAKE} test_version_number_init VN_DIR=tag_prefix
	${WSHANDLER} --version-prefix release- -t ${TYPE} -r tests/version_number -p bump_patch,tag version_number tag_prefix
	grep 'project(foo VERSION 1.2.4)' tests/version_number/tag_prefix/CMakeLists.txt > /dev/null
	git -C tests/version_number/tag_prefix tag --list | grep -qx 'release-1.2.4'
	! git -C tests/version_number/tag_prefix tag --list | grep -qx '1.2.4'
	${WSHANDLER} -x release- -t ${TYPE} -r tests/version_number -p bump_patch,tag version_number tag_prefix
	grep 'project(foo VERSION 1.2.5)' tests/version_number/tag_prefix/CMakeLists.txt > /dev/null
	git -C tests/version_number/tag_prefix tag --list | grep -qx 'release-1.2.5'
	! git -C tests/version_number/tag_prefix tag --list | grep -qx '1.2.5'

	# --- test: invalid tag prefixes fail before version files are mutated ---
	mkdir -p tests/version_number/tag_invalid_prefix
	printf 'cmake_minimum_required(VERSION 3.8)\nproject(foo VERSION 1.2.3)\n' > tests/version_number/tag_invalid_prefix/CMakeLists.txt
	cd tests/version_number/tag_invalid_prefix && git init -q && git add -A \
		&& git -c user.name=test -c user.email=test@test commit -q -m "init" \
		&& git tag 1.2.3
	${MAKE} test_version_number_init VN_DIR=tag_invalid_prefix
	! ${WSHANDLER} --version-prefix 'bad..' -t ${TYPE} -r tests/version_number \
		-p bump_patch,tag version_number tag_invalid_prefix > tests/version_number/tag_invalid_prefix.output 2>&1
	grep -q "Invalid tag name 'bad..1.2.4'" tests/version_number/tag_invalid_prefix.output
	grep 'project(foo VERSION 1.2.3)' tests/version_number/tag_invalid_prefix/CMakeLists.txt > /dev/null
	test "$$(git -C tests/version_number/tag_invalid_prefix rev-list --count HEAD)" = "1"
	git -C tests/version_number/tag_invalid_prefix show-ref --verify --quiet refs/tags/1.2.3

	# --- test: option-like tag prefixes are treated as literal tag names ---
	mkdir -p tests/version_number/tag_option_prefix
	printf 'cmake_minimum_required(VERSION 3.8)\nproject(foo VERSION 1.2.3)\n' > tests/version_number/tag_option_prefix/CMakeLists.txt
	cd tests/version_number/tag_option_prefix && git init -q && git add -A \
		&& git -c user.name=test -c user.email=test@test commit -q -m "init" \
		&& git tag 1.2.3
	${MAKE} test_version_number_init VN_DIR=tag_option_prefix
	${WSHANDLER} --version-prefix -d -t ${TYPE} -r tests/version_number \
		-p set,tag version_number 1.2.3 tag_option_prefix
	git -C tests/version_number/tag_option_prefix show-ref --verify --quiet refs/tags/1.2.3
	git -C tests/version_number/tag_option_prefix show-ref --verify --quiet refs/tags/-d1.2.3

	# --- test: bump policies can create a tag in a tag-only repository ---
	mkdir -p tests/version_number/tag_only
	cd tests/version_number/tag_only && git init -q
	cd tests/version_number/tag_only && printf 'base\n' > file && git add file \
		&& git -c user.name=test -c user.email=test@test commit -q -m "init" && git tag 1.2.3
	${MAKE} test_version_number_init VN_DIR=tag_only
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p bump_patch,tag version_number tag_only
	test "$$(git -C tests/version_number/tag_only rev-list --count HEAD)" = "1"
	test "$$(git -C tests/version_number/tag_only rev-parse 1.2.4^{commit})" = "$$(git -C tests/version_number/tag_only rev-parse HEAD)"
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p set,tag version_number 2.0.0 tag_only
	test "$$(git -C tests/version_number/tag_only rev-list --count HEAD)" = "1"
	test "$$(git -C tests/version_number/tag_only rev-parse 2.0.0^{commit})" = "$$(git -C tests/version_number/tag_only rev-parse HEAD)"
	${WSHANDLER} -t ${TYPE} -r tests/version_number -p set,tag version_number 2.0.0 tag_only 2>&1 | grep "Skipping tag"
	${WSHANDLER} -U -p bump_patch version_number tests/version_number/tag_only tests/version_number/unmanaged
	grep 'project(foo VERSION 9.8.8)' tests/version_number/unmanaged/CMakeLists.txt > /dev/null

	# --- cleanup ---
	rm -rf tests/version_number

test_changelog:
	# Setup: create a test git repo with multiple commits, tags, and a merge commit.
	rm -rf tests/changelog
	mkdir -p tests/changelog/repo
	cd tests/changelog/repo && git init -q
	cd tests/changelog/repo && git config user.email "alice@example.com"
	cd tests/changelog/repo && git config user.name "Alice"
	cd tests/changelog/repo && git config commit.gpgsign false
	cd tests/changelog/repo && echo "1" > a && git add a && git commit -q -m "First commit"
	cd tests/changelog/repo && echo "2" > b && git add b && git commit -q -m "Second commit"
	# Annotated tags with sleep between them so creatordate is distinct and
	# `git tag --sort=creatordate` cannot fall back to alphabetical order.
	cd tests/changelog/repo && git tag -a 1.0.0 -m "Release 1.0.0" 1.0.0 2>/dev/null || git tag -a 1.0.0 -m "Release 1.0.0"
	sleep 2
	cd tests/changelog/repo && git checkout -q -b feature
	cd tests/changelog/repo && echo "feat" > feat && git add feat && git commit -q -m "Feature commit"
	cd tests/changelog/repo && git checkout -q master
	cd tests/changelog/repo && git merge --no-ff -q feature -m "Merge feature branch"
	cd tests/changelog/repo && git tag -a 1.1.0 -m "Release 1.1.0"
	cd tests/changelog/repo && git config user.email "bob@example.com"
	cd tests/changelog/repo && git config user.name "Bob"
	cd tests/changelog/repo && echo "3" > c && git add c && git commit -q -m "Third commit"
	cd tests/changelog/repo && echo "4" > d && git add d && git commit -q -m "Fourth commit"

	# Complete changelog: a section per git tag plus Forthcoming for commits since the last tag.
	# Per-section placement is verified via sed ranges so that substrings landing in the
	# wrong section (e.g. "First commit" appearing under 1.1.0 instead of 1.0.0) are caught.
	${WSHANDLER} -U changelog tests/changelog/repo
	test -f tests/changelog/repo/CHANGELOG.rst
	grep -q '1\.0\.0 ' tests/changelog/repo/CHANGELOG.rst
	grep -q '1\.1\.0 ' tests/changelog/repo/CHANGELOG.rst
	grep -q 'Forthcoming' tests/changelog/repo/CHANGELOG.rst
	# 1.0.0 section: First and Second commits only.
	sed -n '/^1\.0\.0 /,$$p' tests/changelog/repo/CHANGELOG.rst | grep -q 'First commit'
	sed -n '/^1\.0\.0 /,$$p' tests/changelog/repo/CHANGELOG.rst | grep -q 'Second commit'
	! sed -n '/^1\.0\.0 /,$$p' tests/changelog/repo/CHANGELOG.rst | grep -q 'Third commit'
	! sed -n '/^1\.0\.0 /,$$p' tests/changelog/repo/CHANGELOG.rst | grep -q 'Fourth commit'
	! sed -n '/^1\.0\.0 /,$$p' tests/changelog/repo/CHANGELOG.rst | grep -q 'Feature commit'
	# 1.1.0 section: Feature commit only (merge is excluded).
	sed -n '/^1\.1\.0 /,/^1\.0\.0 /p' tests/changelog/repo/CHANGELOG.rst | grep -q 'Feature commit'
	! sed -n '/^1\.1\.0 /,/^1\.0\.0 /p' tests/changelog/repo/CHANGELOG.rst | grep -q 'First commit'
	! sed -n '/^1\.1\.0 /,/^1\.0\.0 /p' tests/changelog/repo/CHANGELOG.rst | grep -q 'Second commit'
	! sed -n '/^1\.1\.0 /,/^1\.0\.0 /p' tests/changelog/repo/CHANGELOG.rst | grep -q 'Third commit'
	! sed -n '/^1\.1\.0 /,/^1\.0\.0 /p' tests/changelog/repo/CHANGELOG.rst | grep -q 'Fourth commit'
	! sed -n '/^1\.1\.0 /,/^1\.0\.0 /p' tests/changelog/repo/CHANGELOG.rst | grep -q 'Merge feature branch'
	# Forthcoming section: Third and Fourth commits only.
	sed -n '/^Forthcoming/,/^1\.1\.0 /p' tests/changelog/repo/CHANGELOG.rst | grep -q 'Third commit'
	sed -n '/^Forthcoming/,/^1\.1\.0 /p' tests/changelog/repo/CHANGELOG.rst | grep -q 'Fourth commit'
	! sed -n '/^Forthcoming/,/^1\.1\.0 /p' tests/changelog/repo/CHANGELOG.rst | grep -q 'First commit'
	! sed -n '/^Forthcoming/,/^1\.1\.0 /p' tests/changelog/repo/CHANGELOG.rst | grep -q 'Second commit'
	! sed -n '/^Forthcoming/,/^1\.1\.0 /p' tests/changelog/repo/CHANGELOG.rst | grep -q 'Feature commit'
	! grep -q 'Merge feature branch' tests/changelog/repo/CHANGELOG.rst

	REAL_GIT=$$(command -v git); \
	mkdir -p tests/changelog/bin; \
	{ \
		printf '#!/usr/bin/env bash\n'; \
		printf 'set -euo pipefail\n'; \
		printf 'if [ "$${1:-}" = tag ]; then exit 129; fi\n'; \
		printf 'exec "%s" "$$@"\n' "$${REAL_GIT}"; \
	} > tests/changelog/bin/git; \
	chmod +x tests/changelog/bin/git; \
	printf 'SENTINEL\n' > tests/changelog/repo/CHANGELOG.rst; \
	! PATH="$(CURDIR)/tests/changelog/bin:$${PATH}" ${WSHANDLER} -U changelog tests/changelog/repo; \
	test "$$(cat tests/changelog/repo/CHANGELOG.rst)" = SENTINEL

	# Non-version tags (those that don't match vX.Y.Z) are also included.
	rm -rf tests/changelog/non_ver
	mkdir -p tests/changelog/non_ver
	cd tests/changelog/non_ver && git init -q
	cd tests/changelog/non_ver && git config user.email "alice@example.com"
	cd tests/changelog/non_ver && git config user.name "Alice"
	cd tests/changelog/non_ver && git config commit.gpgsign false
	cd tests/changelog/non_ver && echo "1" > a && git add a && git commit -q -m "Alpha commit"
	cd tests/changelog/non_ver && git tag alpha
	cd tests/changelog/non_ver && echo "2" > b && git add b && git commit -q -m "Beta commit"
	cd tests/changelog/non_ver && git tag 1.0.0
	cd tests/changelog/non_ver && echo "3" > c && git add c && git commit -q -m "Gamma commit"
	cd tests/changelog/non_ver && git tag release-candidate
	cd tests/changelog/non_ver && echo "4" > d && git add d && git commit -q -m "Delta commit"
	${WSHANDLER} -U changelog tests/changelog/non_ver
	test -f tests/changelog/non_ver/CHANGELOG.rst
	# Sections for every tag (including non-version ones) plus Forthcoming.
	grep -q '^alpha ' tests/changelog/non_ver/CHANGELOG.rst
	grep -q '^1\.0\.0 ' tests/changelog/non_ver/CHANGELOG.rst
	grep -q '^release-candidate ' tests/changelog/non_ver/CHANGELOG.rst
	grep -q 'Forthcoming' tests/changelog/non_ver/CHANGELOG.rst
	grep -q 'Alpha commit' tests/changelog/non_ver/CHANGELOG.rst
	grep -q 'Beta commit' tests/changelog/non_ver/CHANGELOG.rst
	grep -q 'Gamma commit' tests/changelog/non_ver/CHANGELOG.rst
	grep -q 'Delta commit' tests/changelog/non_ver/CHANGELOG.rst

	# -o/--output flag changes the output filename.
	rm -f tests/changelog/repo/CHANGELOG.rst
	${WSHANDLER} -U -o HISTORY.rst changelog tests/changelog/repo
	test -f tests/changelog/repo/HISTORY.rst
	test ! -f tests/changelog/repo/CHANGELOG.rst
	grep -q '1\.0\.0 ' tests/changelog/repo/HISTORY.rst
	grep -q '1\.1\.0 ' tests/changelog/repo/HISTORY.rst
	grep -q 'Forthcoming' tests/changelog/repo/HISTORY.rst
	grep -q 'First commit' tests/changelog/repo/HISTORY.rst
	grep -q 'Second commit' tests/changelog/repo/HISTORY.rst
	grep -q 'Third commit' tests/changelog/repo/HISTORY.rst
	grep -q 'Fourth commit' tests/changelog/repo/HISTORY.rst

	# Repo with no tags: all non-merge commits go into Forthcoming.
	rm -rf tests/changelog/no_tags
	mkdir -p tests/changelog/no_tags
	cd tests/changelog/no_tags && git init -q
	cd tests/changelog/no_tags && git config user.email "a@a" && git config user.name "Author"
	cd tests/changelog/no_tags && git config commit.gpgsign false
	cd tests/changelog/no_tags && echo "1" > a && git add a && git commit -q -m "Only commit"
	${WSHANDLER} -U changelog tests/changelog/no_tags
	test -f tests/changelog/no_tags/CHANGELOG.rst
	grep -q 'Forthcoming' tests/changelog/no_tags/CHANGELOG.rst
	grep -q 'Only commit' tests/changelog/no_tags/CHANGELOG.rst

	# Empty repo: skipped, no output file produced.
	rm -rf tests/changelog/empty
	mkdir -p tests/changelog/empty
	cd tests/changelog/empty && git init -q
	${WSHANDLER} -U changelog tests/changelog/empty
	test ! -f tests/changelog/empty/CHANGELOG.rst

	# Workspace mode with package filtering: only matching repos get a changelog.
	rm -rf tests/changelog/ws
	mkdir -p tests/changelog/ws
	cd tests/changelog/ws && git clone -q ../repo repo_a
	cd tests/changelog/ws && git clone -q ../repo repo_b
ifeq (${TYPE},rosinstall)
	printf -- '- git:\n    local-name: repo_a\n    uri: dummy\n    version: master\n- git:\n    local-name: repo_b\n    uri: dummy\n    version: master\n' > tests/changelog/ws/.${TYPE}
else
	printf 'repositories:\n    repo_a:\n        type: git\n        url: dummy\n        version: master\n    repo_b:\n        type: git\n        url: dummy\n        version: master\n' > tests/changelog/ws/.${TYPE}
endif
	${WSHANDLER} -t ${TYPE} -r tests/changelog/ws changelog repo_a
	test -f tests/changelog/ws/repo_a/CHANGELOG.rst
	test ! -f tests/changelog/ws/repo_b/CHANGELOG.rst
	grep -q '1\.0\.0 ' tests/changelog/ws/repo_a/CHANGELOG.rst
	grep -q '1\.1\.0 ' tests/changelog/ws/repo_a/CHANGELOG.rst
	grep -q 'Forthcoming' tests/changelog/ws/repo_a/CHANGELOG.rst

	# Non-matching pattern: command exits with an error.
	! ${WSHANDLER} -t ${TYPE} -r tests/changelog/ws changelog nonexistent_pattern

	# --target-version overrides the "Forthcoming" section title.
	rm -f tests/changelog/repo/CHANGELOG.rst
	${WSHANDLER} -t ${TYPE} -U --target-version 1.2.0-pre changelog tests/changelog/repo
	grep -q '^1\.2\.0-pre ' tests/changelog/repo/CHANGELOG.rst
	! grep -q '^Forthcoming' tests/changelog/repo/CHANGELOG.rst
	# Tag sections and commits are unaffected by --target-version.
	grep -q '^1\.0\.0 ' tests/changelog/repo/CHANGELOG.rst
	grep -q '^1\.1\.0 ' tests/changelog/repo/CHANGELOG.rst
	grep -q 'Third commit' tests/changelog/repo/CHANGELOG.rst
	grep -q 'Fourth commit' tests/changelog/repo/CHANGELOG.rst

	# --filter restricts which git tags get their own section in the changelog.
	# Reuse the non_ver repo which has alpha, 1.0.0, release-candidate tags.
	rm -f tests/changelog/non_ver/CHANGELOG.rst
	${WSHANDLER} -t ${TYPE} -U --filter '1.*' changelog tests/changelog/non_ver
	test -f tests/changelog/non_ver/CHANGELOG.rst
	# 1.0.0 is kept, alpha and release-candidate are filtered out.
	grep -q '^1\.0\.0 ' tests/changelog/non_ver/CHANGELOG.rst
	! grep -q '^alpha ' tests/changelog/non_ver/CHANGELOG.rst
	! grep -q '^release-candidate ' tests/changelog/non_ver/CHANGELOG.rst
	# Forthcoming section is still emitted for untagged commits.
	grep -q 'Forthcoming' tests/changelog/non_ver/CHANGELOG.rst
	grep -q 'Delta commit' tests/changelog/non_ver/CHANGELOG.rst
	# Filter that matches nothing: only Forthcoming remains.
	rm -f tests/changelog/non_ver/CHANGELOG.rst
	${WSHANDLER} -t ${TYPE} -U --filter 'nonexistent*' changelog tests/changelog/non_ver
	test -f tests/changelog/non_ver/CHANGELOG.rst
	! grep -q '^1\.0\.0 ' tests/changelog/non_ver/CHANGELOG.rst
	! grep -q '^alpha ' tests/changelog/non_ver/CHANGELOG.rst
	! grep -q '^release-candidate ' tests/changelog/non_ver/CHANGELOG.rst
	grep -q 'Forthcoming' tests/changelog/non_ver/CHANGELOG.rst
	# All tagged commits are still in the changelog (in Forthcoming).
	grep -q 'Alpha commit' tests/changelog/non_ver/CHANGELOG.rst
	grep -q 'Beta commit' tests/changelog/non_ver/CHANGELOG.rst
	grep -q 'Gamma commit' tests/changelog/non_ver/CHANGELOG.rst
	grep -q 'Delta commit' tests/changelog/non_ver/CHANGELOG.rst
	# No filter: all tags get sections (sanity check against accidental global change).
	rm -f tests/changelog/non_ver/CHANGELOG.rst
	${WSHANDLER} -t ${TYPE} -U changelog tests/changelog/non_ver
	grep -q '^1\.0\.0 ' tests/changelog/non_ver/CHANGELOG.rst
	grep -q '^alpha ' tests/changelog/non_ver/CHANGELOG.rst
	grep -q '^release-candidate ' tests/changelog/non_ver/CHANGELOG.rst

	# Cleanup.
	rm -rf tests/changelog

test_release: setup_git
	${MAKE} test_release_init

	# --- test: missing version argument should fail ---
	! ${WSHANDLER} -t ${TYPE} -r tests/release release

	# --- test: invalid version format should fail ---
	! ${WSHANDLER} -t ${TYPE} -r tests/release release 1.2.x

	# --- test: invalid tag prefixes fail before release files are mutated ---
	${MAKE} test_release_init
	! ${WSHANDLER} --version-prefix 'bad..' -t ${TYPE} -r tests/release \
		release 4.0.0 repo_a > tests/release/invalid_prefix.output 2>&1
	grep -q "Invalid tag name 'bad..4.0.0'" tests/release/invalid_prefix.output
	grep 'project(foo VERSION 1.0.0)' tests/release/repo_a/CMakeLists.txt > /dev/null
	test ! -e tests/release/repo_a/CHANGELOG.rst
	test "$$(git -C tests/release/repo_a rev-list --count HEAD)" = "2"

	# --- test: full release updates version files, writes changelog, commits, tags ---
	# The 'v' prefix exercises relaxed-version normalization as part of the
	# end-to-end check; bare-format coverage lives in test_version_number.
	${WSHANDLER} -t ${TYPE} -r tests/release release v1.2.3
	grep 'project(foo VERSION 1.2.3)' tests/release/repo_a/CMakeLists.txt > /dev/null
	grep 'project(foo VERSION 1.2.3)' tests/release/repo_b/CMakeLists.txt > /dev/null
	test -f tests/release/repo_a/CHANGELOG.rst
	test -f tests/release/repo_b/CHANGELOG.rst
	# Forthcoming must be renamed to the release version.
	grep -q '^1\.2\.3 ' tests/release/repo_a/CHANGELOG.rst
	! grep -q '^Forthcoming' tests/release/repo_a/CHANGELOG.rst
	grep -q '^1\.2\.3 ' tests/release/repo_b/CHANGELOG.rst
	! grep -q '^Forthcoming' tests/release/repo_b/CHANGELOG.rst
	# Both repos must have the release commit and the git tag.
	git -C tests/release/repo_a tag --list | grep '1\.2\.3' > /dev/null
	git -C tests/release/repo_a log --oneline | grep 'Bump version to 1.2.3' > /dev/null
	git -C tests/release/repo_b tag --list | grep '1\.2\.3' > /dev/null
	git -C tests/release/repo_b log --oneline | grep 'Bump version to 1.2.3' > /dev/null

	# --- test: releasing the same version again skips commit/tag ---
	${WSHANDLER} -t ${TYPE} -r tests/release release 1.2.3 2>&1 | grep "Skipping tag"

	# --- test: repo filtering (only repo_a is released) ---
	${MAKE} test_release_init
	${WSHANDLER} -t ${TYPE} -r tests/release release 2.0.0 repo_a
	# repo_a was released.
	grep 'project(foo VERSION 2.0.0)' tests/release/repo_a/CMakeLists.txt > /dev/null
	git -C tests/release/repo_a tag --list | grep '2\.0\.0' > /dev/null
	# repo_b was NOT released: still at 1.0.0, no 2.0.0 tag, no CHANGELOG.rst.
	grep 'project(foo VERSION 1.0.0)' tests/release/repo_b/CMakeLists.txt > /dev/null
	! git -C tests/release/repo_b tag --list | grep '2\.0\.0' > /dev/null
	test -f tests/release/repo_a/CHANGELOG.rst
	test ! -f tests/release/repo_b/CHANGELOG.rst

	# --- test: --unmanaged mode (operates on a directory directly) ---
	rm -rf tests/release/unmanaged
	mkdir -p tests/release/unmanaged
	cp tests/version_number_data/all/CMakeLists.txt tests/release/unmanaged/
	cd tests/release/unmanaged && git init -q && \
		git add -A && git commit -q -m "init"
	${WSHANDLER} -U release 3.4.5 tests/release/unmanaged
	grep 'project(foo VERSION 3.4.5)' tests/release/unmanaged/CMakeLists.txt > /dev/null
	test -f tests/release/unmanaged/CHANGELOG.rst
	grep -q '^3\.4\.5 ' tests/release/unmanaged/CHANGELOG.rst
	git -C tests/release/unmanaged tag --list | grep '3\.4\.5' > /dev/null

	# --- test: bump_patch policy works without <VERSION> and still tags ---
	${MAKE} test_release_init
	${WSHANDLER} -t ${TYPE} -r tests/release -p bump_patch release
	grep 'project(foo VERSION 1.0.1)' tests/release/repo_a/CMakeLists.txt > /dev/null
	grep 'project(foo VERSION 1.0.1)' tests/release/repo_b/CMakeLists.txt > /dev/null
	# changelog is generated; its top section is titled with the computed version
	grep -q '^1\.0\.1 ' tests/release/repo_a/CHANGELOG.rst
	! grep -q '^Forthcoming' tests/release/repo_a/CHANGELOG.rst
	git -C tests/release/repo_a tag --list | grep '1\.0\.1' > /dev/null
	git -C tests/release/repo_a log --oneline | grep 'Bump version to 1.0.1' > /dev/null
	git -C tests/release/repo_b tag --list | grep '1\.0\.1' > /dev/null

	# --- test: default set release tags a tag-only repository ---
	${MAKE} test_release_init
	git -C tests/release/repo_a rm -q CMakeLists.txt
	git -C tests/release/repo_a commit -q -m "remove version file"
	${WSHANDLER} -t ${TYPE} -r tests/release release 2.1.0 repo_a
	test -f tests/release/repo_a/CHANGELOG.rst
	grep -q '^2\.1\.0 ' tests/release/repo_a/CHANGELOG.rst
	test "$$(git -C tests/release/repo_a rev-list --count HEAD)" = "3"
	test "$$(git -C tests/release/repo_a rev-parse 2.1.0^{commit})" = "$$(git -C tests/release/repo_a rev-parse HEAD)"

	# --- test: bump release handles version files in nested package directories ---
	${MAKE} test_release_init
	rm tests/release/repo_a/CMakeLists.txt
	mkdir -p tests/release/repo_a/pkg_a tests/release/repo_a/pkg_b
	cp tests/version_number_data/all/CMakeLists.txt tests/release/repo_a/pkg_a/
	cp tests/version_number_data/all/CMakeLists.txt tests/release/repo_a/pkg_b/
	git -C tests/release/repo_a add -A
	git -C tests/release/repo_a commit -q -m "nested packages"
	${WSHANDLER} -t ${TYPE} -r tests/release -p bump_patch release repo_a
	grep 'project(foo VERSION 1.0.1)' tests/release/repo_a/pkg_a/CMakeLists.txt > /dev/null
	grep 'project(foo VERSION 1.0.1)' tests/release/repo_a/pkg_b/CMakeLists.txt > /dev/null
	test -f tests/release/repo_a/CHANGELOG.rst
	test ! -f tests/release/repo_a/pkg_a/CHANGELOG.rst
	test ! -f tests/release/repo_a/pkg_b/CHANGELOG.rst
	git -C tests/release/repo_a tag --list | grep '1\.0\.1' > /dev/null

	# --- test: explicit set,tag policy matches the default behavior ---
	${MAKE} test_release_init
	${WSHANDLER} -t ${TYPE} -r tests/release -p set,tag release 5.0.0
	grep 'project(foo VERSION 5.0.0)' tests/release/repo_a/CMakeLists.txt > /dev/null
	grep -q '^5\.0\.0 ' tests/release/repo_a/CHANGELOG.rst
	git -C tests/release/repo_a tag --list | grep '5\.0\.0' > /dev/null

	# --- test: unsupported policy should fail ---
	! ${WSHANDLER} -t ${TYPE} -r tests/release -p bogus_policy release 1.2.3

	# --- test: with bump policies the first argument is a repo pattern ---
	${MAKE} test_release_init
	! ${WSHANDLER} -t ${TYPE} -r tests/release -p bump_patch release nonexistent_repo

	# --- cleanup ---
	rm -rf tests/release

changelog:
	${WSHANDLER} -U changelog .

shellcheck:
	shellcheck wshandler

clean:
	rm -Rf build

WGET=wget --progress=dot:giga --timestamping --no-check-certificate
# aarch64
export ARCH?=x86_64
# arm64
YQ_ARCH?=amd64
APPDIR=build/appimage/AppDir_${ARCH}/

# --appimage-help
appimage:
	rm -Rf ${APPDIR}
	mkdir -p ${APPDIR}/usr/bin
	# https://github.com/AppImage/type2-runtime/issues/47
	# ${WGET} https://github.com/AppImage/AppImageKit/releases/download/continuous/appimagetool-x86_64.AppImage
	cd build/appimage \
		&& ${WGET} https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-x86_64.AppImage \
		&& ${WGET} https://github.com/mikefarah/yq/releases/latest/download/yq_linux_${YQ_ARCH}.tar.gz \
		&& tar -xf 'yq_linux_${YQ_ARCH}.tar.gz' -O > "AppDir_${ARCH}/usr/bin/yq" \
		&& chmod +x appimagetool-x86_64.AppImage
	cp wshandler "${APPDIR}/usr/bin/"
	test -z "${WSHANDLER_VERSION}" || sed -i -e "s/WSH_VERSION=/WSH_VERSION=${WSHANDLER_VERSION}/g" "${APPDIR}/usr/bin/wshandler"
	cp appimage/AppRun "${APPDIR}/AppRun"
	chmod +x "${APPDIR}/AppRun"
	chmod +x "${APPDIR}/usr/bin/yq"
	cp appimage/wshandler.png "${APPDIR}"
	cp appimage/wshandler.desktop "${APPDIR}"
	# --appimage-extract-and-run to avoid dependency on fuse in CI
	cd build/appimage \
		&& ./appimagetool-x86_64.AppImage --appimage-extract-and-run \
		AppDir_${ARCH} wshandler-yq-${ARCH}.AppImage
	# broken?
	# --updateinformation "gh-releases-zsync|asherikov|wshandler|latest|wshandler-${ARCH}.AppImage.zsync"

appimage_deps:
	sudo apt update
	sudo apt install -y --no-install-recommends desktop-file-utils zsync

setup_git:
	git config user.name > /dev/null \
		|| (git config --global user.email "you@example.com" && git config --global user.name "Your Name")

.PHONY: appimage
