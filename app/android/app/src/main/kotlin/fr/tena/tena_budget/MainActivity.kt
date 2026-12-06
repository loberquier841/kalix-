package fr.tena.tena_budget

import io.flutter.embedding.android.FlutterFragmentActivity

// FlutterFragmentActivity (et non FlutterActivity) : requis par local_auth pour
// l'authentification biométrique (androidx.fragment.app.FragmentActivity).
class MainActivity : FlutterFragmentActivity()
