Name:           smart
Version:        26.12
Release:        1%{?dist}
Summary:        String matching algorithms research tool

# GPL-3.0-or-later: smart
# BSD-2-Clause: source/algos/include/timer.h
# BSD-3-Clause: source/algos/hc?.c, fhc?.c, lhc?.c, shc?.c (Matt Palmer)
# MIT: source/algos/musl*.c, source/algos/include/search_large.h (musl)
# LicenseRef-SMART-2011: source/algos/fs-w*.c, fsbndm-w*.c, sbndm-w*.c, a
#   BSD-style license of Simone Faro and Thierry Lecroq (keep the notice,
#   mark modified versions, no endorsement), not yet in fedora-license-data
# LicenseRef-Fedora-Public-Domain: the Canterbury and Protein corpus texts,
#   and the Project Gutenberg eBooks of smart-data
License:        GPL-3.0-or-later AND BSD-2-Clause AND BSD-3-Clause AND MIT AND LicenseRef-SMART-2011
URL:            https://github.com/rurban/smart
# The archive of the tag without the files whose license is not clear:
# data/italianTexts, data/midimusic, and the unused results/js/RGraph.*.
# pkg/releaser.sh makes it, or `make dist`:
#   curl -L %%{url}/archive/refs/tags/%%{version}.tar.gz | tar xz
#   cd smart-%%{version} && rm -rf data/italianTexts data/midimusic \
#     results/js/RGraph.* && cd ..
#   tar cJf smart-%%{version}-clean.tar.xz smart-%%{version}
Source0:        %{name}-%{version}-clean.tar.xz

BuildRequires:  gcc
BuildRequires:  make
# shuf and timeout
BuildRequires:  coreutils
# the asan.lst target
BuildRequires:  perl-interpreter
# hpbm uses OpenMP
BuildRequires:  libgomp

Requires:       %{name}-data = %{version}-%{release}

%description
SMART (String Matching Algorithm Research Tool) implements almost all
exact string matching algorithms published since 1970, about 270 of
them, in C, and compares their running times on texts of different
alphabets and pattern lengths. All the algorithms are tested for
correctness and fixed for memory overflows, with bounded pattern and
text lengths.

smart runs the benchmarks, smart-test checks an algorithm against brute
force, smart-select chooses the algorithms to run, and smart-show prints
the license. The algorithms are in %{_libexecdir}/smart.

%package data
Summary:        Texts for the SMART string matching benchmarks
License:        LicenseRef-Fedora-Public-Domain AND GPL-3.0-or-later
BuildArch:      noarch

%description data
The texts that the SMART benchmarks search: English, French and Chinese
natural language texts, a genome, protein sequences and random texts
over alphabets of 2 to 256 characters.

%prep
%autosetup -p1

%global smart_make \\\
  NATIVE=0 CC=gcc CFLAGS="%{build_cflags}" LDFLAGS="%{build_ldflags}" \\\
  MACHINE=%{_target_cpu} \\\
  PREFIX=%{_prefix} bindir=%{_bindir} libexecdir=%{_libexecdir} \\\
  datadir=%{_datadir}

%build
%make_build %{smart_make} all data/.textgen-stamp

%install
%make_install %{smart_make}

%check
# a few algorithms of each kind: the full benchmark takes hours
for t in bf bm hor kmp bmh2 musl1 tbm so ssm qf33 fndm twfr3; do
  echo $t
  SMART_BINDIR=bin SMART_DATADIR=. ./test $t -nv
done

%files
%license LICENSE copyright.txt
%doc README.md
%{_bindir}/smart
%{_bindir}/smart-test
%{_bindir}/smart-select
%{_bindir}/smart-show
%{_libexecdir}/smart/

%files data
%license LICENSE copyright.txt
%{_datadir}/smart/

%changelog
* Thu Dec 31 2026 Reini Urban <reini.urban@gmail.com> - 26.12-1
- Initial package
