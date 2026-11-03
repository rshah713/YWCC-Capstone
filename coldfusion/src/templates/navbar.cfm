<div class="nav-top-box">
    <cfoutput>
        <img class="nav-content-top" src="#application.logoPath#" />
        <a class="nav-content-top nav-brand" href="/dashboard.cfm">#encodeForHTML(application.softwareName)#</a>
        <cfif structKeyExists(session, "role") AND session.role EQ "doctor">
            <a class="nav-content-top nav-link" href="/prescription-entry.cfm">Prescription Entry</a>
        </cfif>
        <cfif structKeyExists(session, "role") AND session.role NEQ "">
            <p class="nav-portal-label">#encodeForHTML(session.role)# portal</p>
        </cfif>
    </cfoutput>
</div>