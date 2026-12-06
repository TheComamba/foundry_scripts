import argparse
import datetime
import json
from dotenv import load_dotenv # type: ignore
import os
import re
import requests
import subprocess
import time

foundry_api_endpoint = "https://api.foundryvtt.com/_api/packages/release_version/"

def str2bool(v):
    if isinstance(v, bool):
       return v
    if v.lower() in ('yes', 'true', 't', 'y', '1'):
        return True
    elif v.lower() in ('no', 'false', 'f', 'n', '0'):
        return False
    else:
        raise argparse.ArgumentTypeError('Boolean value expected.')

parser = argparse.ArgumentParser()
parser.add_argument('--dry_run', type=str2bool, default=True, help='Needs to be explicitly set to False to actually release the module.')

args = parser.parse_args()

def prepare_headers():
    load_dotenv()
    foundry_api_key = os.getenv('FOUNDRY_API_KEY')
    if not foundry_api_key:
        raise ValueError("FOUNDRY_API_KEY is not set in the environment or .env file. Go on the page to edit your module and find it there, just above the Save button.")

    return {
        'Content-Type': 'application/json',
        'Authorization': foundry_api_key
    }

def get_manifest():
    with open("src/module.json", 'r') as file:
        return json.load(file)

def get_project_name():
    return os.path.basename(os.getcwd())

def manifest_url(version):
    project_name = get_project_name()
    return f"https://raw.githubusercontent.com/TheComamba/{project_name}/refs/tags/v{version}/src/module.json"

def release_notes_url(version):
    project_name = get_project_name()
    return f"https://github.com/TheComamba/{project_name}/blob/v{version}/release_notes/{version}.md"
    
def get_data(manifest):
    version = manifest.get("version")
    return {
        "id": manifest.get("id"),
        "dry-run": args.dry_run,
        "release": {
            "version": version,
            "manifest": manifest_url(version),
            "notes": release_notes_url(version),
            "compatibility": manifest.get("compatibility"),
        }
    }

def check_to_be_on_main_branch():
    branch = os.popen("git branch --show-current").read().strip()
    if branch != "main":
        raise ValueError("You need to be on the main branch to release a new version")

def release_notes_path(version):
    return f"release_notes/{version}.md"

def dated_release_notes_header(version):
    today = datetime.date.today().isoformat()
    return f"# {version} ({today})"

def check_release_notes_header(version):
    path = release_notes_path(version)
    if not os.path.isfile(path):
        raise ValueError(f"Release notes {path} do not exist")
    with open(path, 'r') as file:
        first_line = file.readline().rstrip("\n")
    if re.fullmatch(rf"# {re.escape(version)} \(\d{{4}}-\d{{2}}-\d{{2}}\)", first_line):
        return False
    if first_line.strip() != f"# {version}":
        raise ValueError(f"Unexpected first line in {path}: '{first_line}'. Expected '# {version}'.")
    return True

def add_date_to_release_notes(version):
    path = release_notes_path(version)
    header = dated_release_notes_header(version)
    if not check_release_notes_header(version):
        print(f"{path} already contains a date.")
        return
    if args.dry_run:
        print(f"Would set the header of {path} to '{header}'.")
        return
    with open(path, 'r') as file:
        lines = file.readlines()
    lines[0] = header + "\n"
    with open(path, 'w') as file:
        file.writelines(lines)
    subprocess.run(["git", "add", path], check=True)
    subprocess.run(["git", "commit", "-m", f"Releasing v{version}."], check=True)
    subprocess.run(["git", "push"], check=True)

def tag_with_version(version):
    os.system(f"git tag v{version}")
    os.system(f"git push origin v{version}")

def check_url_existence(url):
    response = requests.get(url)
    if response.status_code == 200:
        return True
    else:
        return False

def wait_for_url_to_exists(url):
    max_retries = 10
    while not check_url_existence(url):
        print(f"Waiting one combat round for {url} to exist...")
        time.sleep(6)
        max_retries -= 1
        if max_retries == 0:
            raise ValueError(f"Timed out waiting for {url} to exist")

headers = prepare_headers()
manifest = get_manifest()
version = manifest.get("version")
data = get_data(manifest)

if not args.dry_run:
    check_to_be_on_main_branch()
add_date_to_release_notes(version)
if not args.dry_run:
    tag_with_version(version)
    wait_for_url_to_exists(manifest_url(version))
    wait_for_url_to_exists(release_notes_url(version))

response = requests.post(foundry_api_endpoint, headers=headers, data=json.dumps(data))
response_data = response.json()

print(response_data)
