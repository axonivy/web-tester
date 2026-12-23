#!/bin/bash
set -euo pipefail

newVersion=$1
currentVersion=$(mvn -N -q -DforceStdout help:evaluate -Dexpression=project.version)

echo "Raising the test aggregator and fixture to $newVersion"
mvn -B -N -f pom.test.xml versions:set versions:commit -DnewVersion="$newVersion"
mvn -B -f web-tester-fixture/pom.xml versions:set versions:commit -DnewVersion="$newVersion"

echo "Raising version and all submodules of pom.xml to $newVersion"
mvn -B versions:set versions:commit -DnewVersion="$newVersion" -DprocessAllModules

echo "Updating the parent version in pom.test.xml to $newVersion"
sed -i -E "/<parent>/,/<\/parent>/s/<version>[^<]*<\/version>/<version>$newVersion<\/version>/" pom.test.xml

IFS=. read -r newMajor newMinor _ <<< "$newVersion"
IFS=. read -r currentMajor currentMinor _ <<< "$currentVersion"
if (( newMajor == currentMajor && newMinor == currentMinor )); then
  exit 0
fi

for badge in web-lts prime-lts bom-lts; do
  badgePattern="^(\[$badge\]: .*versionPrefix=)[0-9]+"
  if ! grep -Eq "$badgePattern" README.md; then
    echo "Cannot update $badge badge: expected versionPrefix in README.md." >&2
    exit 1
  fi
  sed -i -E "s/$badgePattern/\1$newMajor/" README.md
done
