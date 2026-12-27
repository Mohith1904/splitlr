bash <<'END'
# Lets one GitHub repository publish to one Firebase project. No password is made: Google
# recognises the repository itself, and only its branch main. It can't read the database.
P=your-project-id R=your-name/your-repository A=github-deploy@$P.iam.gserviceaccount.com
# GitHub ignores capital letters in a name, Google doesn't: take it the way GitHub writes it.
ask() { curl -fsS -m 15 https://api.github.com/$1 2>/dev/null | grep -o "\"$2\": *\"[^\"]*\"" | head -1 | cut -d'"' -f4; }
W=$(ask repos/$R full_name); [ "$W" ] || W=$(ask users/${R%/*} login)/${R#*/}
[ "${W%/*}" ] && R=$W
gcloud config set project $P -q
gcloud services enable iam.googleapis.com iamcredentials.googleapis.com sts.googleapis.com cloudresourcemanager.googleapis.com firebasehosting.googleapis.com firebaserules.googleapis.com firebaseappdistribution.googleapis.com
gcloud iam service-accounts describe $A >/dev/null 2>&1 || gcloud iam service-accounts create github-deploy --display-name="Publishes Splitlr from GitHub"
sleep 8
for r in firebasehosting.admin firebaserules.admin datastore.indexAdmin firebaseappdistro.admin serviceusage.serviceUsageConsumer serviceusage.apiKeysViewer; do
  gcloud projects add-iam-policy-binding $P --member="serviceAccount:$A" --role="roles/$r" --condition=None -q >/dev/null && echo "may $r"
done
gcloud iam workload-identity-pools describe github --location=global >/dev/null 2>&1 || gcloud iam workload-identity-pools create github --location=global --display-name=GitHub
gcloud iam workload-identity-pools providers describe splitlr --location=global --workload-identity-pool=github >/dev/null 2>&1 && DO=update-oidc || DO=create-oidc
gcloud iam workload-identity-pools providers $DO splitlr --location=global --workload-identity-pool=github --issuer-uri=https://token.actions.githubusercontent.com --attribute-mapping="google.subject=assertion.sub,attribute.repository=assertion.repository" --attribute-condition="assertion.repository=='$R' && assertion.ref=='refs/heads/main'"
N=$(gcloud projects describe $P --format="value(projectNumber)")
gcloud iam service-accounts add-iam-policy-binding $A --role=roles/iam.workloadIdentityUser --member="principalSet://iam.googleapis.com/projects/$N/locations/global/workloadIdentityPools/github/attribute.repository/$R" -q >/dev/null && echo "DONE: $R may publish to $P"
END
